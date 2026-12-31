// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:keepr_matrix/matrix_sdk.dart' as base;
import 'package:keepr_matrix/matrix_sdk_base.dart' show MediaRetentionPolicy;
import 'package:keepr_matrix/matrix_sdk_crypto.dart' as crypto;
import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:keepr_matrix/ruma_events.dart' as events;

import 'core_chats.dart';
import 'core_directory.dart';
import 'core_inside.dart';
import 'core_confirm.dart';
import 'core_keys.dart';
import 'core_library.dart';
import 'core_messages.dart';
import 'core_news.dart';
import 'core_notice.dart';
import 'core_problem.dart';
import 'core_room.dart';
import 'core_online.dart';
import 'core_calls.dart';
import 'core_laws.dart';
import 'core_packs.dart';
import 'core_server.dart';
import 'core_status.dart';
import 'core_tags.dart';

/// Where secrets are kept (the phone's secure storage).
abstract class CoreVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// What the account needs from the phone.
class CorePlace {
  /// A folder of the new engine's own, apart from today's Keepr.
  final String folder;
  final CoreVault vault;

  /// The network's proxy (host:port), if it has one.
  final String? proxy;
  final Future<void> Function()? prepare;

  const CorePlace({
    required this.folder,
    required this.vault,
    this.proxy,
    this.prepare,
  });
}

enum CoreSync { starting, online, offline, stopped }

/// How far a sign-in is.
enum CoreStep { serverFound, signedIn }

enum CoreRole { owner, admin, mod, member }

/// How sure it is that someone is who they say.
class CoreTrust {
  /// You compared pictures with them.
  final bool confirmed;

  /// Their keys aren't the ones they had when you did.
  final bool changed;

  /// Devices they haven't confirmed as theirs.
  final int unsure;
  const CoreTrust({
    required this.confirmed,
    this.changed = false,
    this.unsure = 0,
  });
}

/// Someone, as others see them.
class CorePerson {
  final String id;
  final String? name;
  final String? picture;

  /// What they may do in the chat they were looked up in.
  final CoreRole role;
  const CorePerson({
    required this.id,
    this.name,
    this.picture,
    this.role = CoreRole.member,
  });

  CorePerson._(rust.UserProfile p)
    : this(id: p.userId, name: p.displayName, picture: p.avatarUrl);
}

/// What a server's own sign-in page says about the app.
class CoreAppCard {
  final String name, site;

  /// Where the page goes back to: an address only this app opens.
  final String back;
  final String? logo, terms, privacy;
  const CoreAppCard({
    required this.name,
    required this.site,
    required this.back,
    this.logo,
    this.terms,
    this.privacy,
  });
}

/// An access that ran out was renewed: the next start needs the new one.
class _Renewed implements rust.ClientSessionDelegate {
  final CorePlace _place;
  _Renewed(this._place);

  // only asked for when two programs share an account
  @override
  rust.Session retrieveSessionFromKeychain(String userId) =>
      throw StateError('Not kept here');

  @override
  void saveSessionInKeychain(rust.Session session) => unawaited(
    CoreAccount._change(
      _place,
      (kept) =>
          kept['user'] == session.userId && kept['device'] == session.deviceId
          ? {
              ...kept,
              'token': session.accessToken,
              'refresh': session.refreshToken,
              'oauth': session.oauthData,
            }
          : kept,
    ),
  );
}

/// A signed-in account.
class CoreAccount
    implements
        rust.SyncServiceStateObserver,
        rust.SendQueueRoomErrorListener,
        rust.NotificationSettingsDelegate {
  static const _key = 'keepr.core.account';

  final rust.Client _client;
  final CorePlace _place;
  final String _slot;
  final _syncs = StreamController<CoreSync>.broadcast();
  rust.SyncService? _service;
  rust.TaskHandle? _state;
  rust.TaskHandle? _sendErrors;
  Timer? _retry;
  CoreChats? _chats;
  CoreChats? _spaces;
  CoreInside? _inside;
  CoreKeys? _keys;
  CoreConfirm? _confirm;
  CoreStatuses? _statuses;
  CoreTags? _tags;
  StreamSubscription<void>? _people;
  rust.NotificationSettings? _settings;
  CoreSync _sync = CoreSync.starting;

  /// Keys only go to devices their owners have confirmed. Off until this
  /// device is confirmed itself (nothing could be sent otherwise).
  final bool strict;

  /// It's confirmed now: opening the account again makes it strict.
  bool get turnsStrict => !strict && keys.confirmed;
  StreamSubscription<void>? _watch;

  final _news = StreamController<CoreNews>.broadcast();
  rust.TaskHandle? _ear;

  /// Everything that comes in from now on, in every chat.
  Stream<CoreNews> get news => _news.stream;

  final _notices = StreamController<CoreNotice>.broadcast();
  rust.NotificationClient? _looker;

  /// What the account's rules say you should be told about, as it comes in.
  Stream<CoreNotice> get notices => _notices.stream;

  CoreAccount._(this._client, this._place, this._slot, {this.strict = false});

  String get id => _client.userId();

  /// This device.
  String get device => _client.deviceId();
  CoreSync get sync => _sync;
  Stream<CoreSync> get syncs => _syncs.stream;
  CoreChats get chats => _chats!;

  /// The spaces you're in or invited to.
  CoreChats get spaces => _spaces!;

  /// What this device may read.
  CoreKeys get keys => _keys!;

  /// Two devices making sure of each other.
  CoreConfirm get confirm => _confirm!;

  /// Yours and other people's.
  CoreStatuses get statuses => _statuses!;

  /// Who's online, of the people on the screen.
  late final CoreOnline online = CoreOnline(
    (person) => _server.online(person),
    () => _sync == CoreSync.online && _front,
  );

  /// Calls in this account's chats.
  CoreCalls get calls => _calls ??= CoreCalls(_client, () => _server);
  CoreCalls? _calls;

  /// The group tags by people's names.
  CoreTags get tags => _tags!;

  /// Which chats live in which space.
  CoreInside get inside => _inside!;

  /// Is someone signed in here already?
  static Future<bool> any(CorePlace place) async =>
      await place.vault.read(_key) != null;

  /// Signs in with a password. [server] is a name like `example.org` or a
  /// full address.
  static Future<CoreAccount> signIn({
    required CorePlace place,
    required String server,
    required String name,
    required String password,
    required String device,
    void Function(CoreStep step)? onStep,
    // for a brand new account: it gets its keys while signing in
    bool makeKeys = false,
  }) => _enter(
    place: place,
    server: server,
    onStep: onStep,
    makeKeys: makeKeys,
    how: (client) => client.login(
      username: name,
      password: password,
      initialDeviceName: device,
      deviceId: null,
    ),
  );

  /// Signs in with the one-time code another device showed ([loginCode]).
  static Future<CoreAccount> signInWithCode({
    required CorePlace place,
    required String server,
    required String code,
    required String device,
    void Function(CoreStep step)? onStep,
  }) async {
    final account = await _enter(
      place: place,
      server: server,
      onStep: onStep,
      how: (client) async {
        final way = await client.startSsoLogin(
          redirectUrl: 'keepr://login',
          idpId: null,
        );
        await way.finish(
          callbackUrl: Uri(
            scheme: 'keepr',
            host: 'login',
            queryParameters: {'loginToken': code},
          ).toString(),
        );
      },
    );
    unawaited(account._name(device));
    return account;
  }

  /// Signs in, or makes an account ([create]), on the server's own page.
  /// [open] shows it and gives back the address it ended at, which starts
  /// with [app]'s own scheme.
  static Future<CoreAccount> throughBrowser({
    required CorePlace place,
    required String server,
    required CoreAppCard app,
    required bool create,
    required String device,
    required Future<String> Function(Uri page) open,
    void Function(CoreStep step)? onStep,
  }) async {
    final account = await _enter(
      place: place,
      server: server,
      onStep: onStep,
      makeKeys: create,
      how: (client) async {
        final can = await client.homeserverLoginDetails();
        if (can.supportsOauthLogin()) {
          final at = await client.urlForOauth(
            oauthConfiguration: rust.OAuthConfiguration(
              clientName: app.name,
              redirectUri: app.back,
              clientUri: app.site,
              logoUri: app.logo,
              tosUri: app.terms,
              policyUri: app.privacy,
              staticRegistrations: const {},
            ),
            prompt: create ? rust.CreateOAuthPrompt() : null,
            loginHint: null,
            deviceId: null,
            additionalScopes: null,
          );
          final String back;
          try {
            back = await open(Uri.parse(at.loginUrl()));
          } catch (_) {
            await client.abortOauthAuth(authorizationData: at);
            rethrow;
          }
          await client.loginWithOauthCallback(callbackUrl: back);
        } else if (can.supportsSsoLogin()) {
          final way = await client.startSsoLogin(
            redirectUrl: app.back,
            idpId: null,
          );
          await way.finish(callbackUrl: await open(Uri.parse(way.url())));
        } else {
          throw const CoreProblem(CoreTrouble.closed, 'No page to sign in');
        }
      },
    );
    unawaited(account._name(device));
    return account;
  }

  /// What the other devices are called in the list of sign-ins.
  Future<void> _name(String name) async {
    try {
      await _server.rename(device, name);
    } catch (_) {
      // it keeps the name the server gave it
    }
  }

  static Future<CoreAccount> _enter({
    required CorePlace place,
    required String server,
    required Future<void> Function(rust.Client client) how,
    void Function(CoreStep step)? onStep,
    bool makeKeys = false,
  }) async {
    if (await any(place)) throw StateError('Someone is signed in already');
    final slot = List.generate(
      16,
      (_) => Random.secure().nextInt(16).toRadixString(16),
    ).join();
    final key = _newKey();
    rust.Client? client;
    try {
      client = await _open(
        place,
        slot,
        key,
        (b) => b
            .serverNameOrHomeserverUrl(serverNameOrUrl: server)
            .autoEnableCrossSigning(autoEnableCrossSigning: makeKeys),
      );
      onStep?.call(CoreStep.serverFound);
      await how(client);
      onStep?.call(CoreStep.signedIn);
      final s = client.session();
      await place.vault.write(
        _key,
        jsonEncode({
          'slot': slot,
          'key': base64Encode(key),
          'token': s.accessToken,
          'refresh': ?s.refreshToken,
          'oauth': ?s.oauthData,
          'user': s.userId,
          'device': s.deviceId,
          'server': s.homeserverUrl,
          'sync': s.slidingSyncVersion.name,
        }),
      );
      final account = CoreAccount._(client, place, slot);
      await account._start();
      return account;
    } catch (e, s) {
      // nothing half done stays behind
      if (client != null) {
        try {
          await client.logout();
        } catch (_) {}
      }
      client?.dispose();
      await place.vault.delete(_key);
      await _clear(place, slot);
      Error.throwWithStackTrace(CoreProblem.from(e), s);
    }
  }

  /// Opens the account that's signed in here, or null when there is none.
  /// Works without a connection.
  static Future<CoreAccount?> reopen(CorePlace place) async {
    final kept = await place.vault.read(_key);
    if (kept == null) return null;
    rust.Client? client;
    try {
      final j = jsonDecode(kept) as Map<String, Object?>;
      final slot = j['slot'] as String;
      final strict = j['strict'] == true;
      final server = j['server'] as String;
      final version = rust.SlidingSyncVersion.values.byName(
        j['sync'] as String,
      );
      client = await _open(
        place,
        slot,
        base64Decode(j['key'] as String),
        strict: strict,
        // everything known already: no questions to the server
        (b) => b
            .homeserverUrl(url: server)
            .slidingSyncVersionBuilder(
              versionBuilder: switch (version) {
                rust.SlidingSyncVersion.stable =>
                  rust.SlidingSyncVersionBuilder.stable,
                rust.SlidingSyncVersion.unstable =>
                  rust.SlidingSyncVersionBuilder.unstable,
                rust.SlidingSyncVersion.none =>
                  rust.SlidingSyncVersionBuilder.none,
              },
            ),
      );
      await client.restoreSession(
        session: rust.Session(
          accessToken: j['token'] as String,
          refreshToken: j['refresh'] as String?,
          oauthData: j['oauth'] as String?,
          userId: j['user'] as String,
          deviceId: j['device'] as String,
          homeserverUrl: server,
          slidingSyncVersion: version,
        ),
      );
      final account = CoreAccount._(client, place, slot, strict: strict);
      await account._start();
      return account;
    } catch (e, s) {
      // the account stays: the next try may work
      client?.dispose();
      Error.throwWithStackTrace(CoreProblem.from(e), s);
    }
  }

  /// Can this phone use [server]? Throws a [CoreProblem] when not. Nobody
  /// signs in. Gives its real address, and whether it knows passwords or has
  /// a page of its own to sign in.
  static Future<({String address, bool password, bool page})> reach(
    CorePlace place,
    String server,
  ) async {
    const slot = 'reach';
    rust.Client? client;
    try {
      client = await _open(
        place,
        slot,
        _newKey(),
        (b) => b.serverNameOrHomeserverUrl(serverNameOrUrl: server),
      );
      final can = await client.homeserverLoginDetails();
      return (
        address: can.url(),
        password: can.supportsPasswordLogin(),
        page: can.supportsOauthLogin() || can.supportsSsoLogin(),
      );
    } catch (e, s) {
      Error.throwWithStackTrace(CoreProblem.from(e), s);
    } finally {
      client?.dispose();
      await _clear(place, slot);
    }
  }

  static Uint8List _newKey() {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(32, (_) => r.nextInt(256)));
  }

  static Future<rust.Client> _open(
    CorePlace place,
    String slot,
    Uint8List key,
    rust.ClientBuilder Function(rust.ClientBuilder) server, {
    bool strict = false,
  }) async {
    await CoreLibrary.start(prepare: place.prepare);
    final data = Directory('${place.folder}/$slot/data');
    final cache = Directory('${place.folder}/$slot/cache');
    await data.create(recursive: true);
    await cache.create(recursive: true);
    final builder = rust.ClientBuilder()
        .sqliteStore(
          config: rust.SqliteStoreBuilder(
            dataPath: data.path,
            cachePath: cache.path,
          ).key(key: key),
        )
        .slidingSyncVersionBuilder(
          versionBuilder: rust.SlidingSyncVersionBuilder.discover,
        )
        // an access that runs out is renewed; the new one is kept
        .setSessionDelegate(sessionDelegate: _Renewed(place))
        // an account's keys are only made when asked for, never by the way
        .autoEnableCrossSigning(autoEnableCrossSigning: false)
        .autoEnableBackups(autoEnableBackups: false)
        // once this device is unlocked it's as strict as people expect: keys
        // go only to devices their owners have confirmed
        .roomKeyRecipientStrategy(
          strategy: strict
              ? crypto.CollectStrategy.identityBasedStrategy
              : crypto.CollectStrategy.allDevices,
        )
        // a message that can't be read asks the backup for its key
        .backupDownloadStrategy(
          backupDownloadStrategy:
              base.BackupDownloadStrategy.afterDecryptionFailure,
        )
        .httpSettings(settings: rust.HttpSettings(proxy: place.proxy));
    return server(builder).build();
  }

  static Future<void> _clear(CorePlace place, String slot) async {
    final d = Directory('${place.folder}/$slot');
    if (await d.exists()) await d.delete(recursive: true);
  }

  Future<void> _start() async {
    final service = _service = await _client
        .syncService()
        // a lost connection waits for the network instead of stopping
        .withOfflineMode()
        .finish();
    _state = service.state(listener: this);
    _sendErrors = _client.subscribeToSendQueueStatus(listener: this);
    _ear = _client.subscribeToNewEvents(
      listener: CoreNewsEar(id, (n) {
        if (!_news.isClosed) _news.add(n);
      }),
    );
    await _client.registerNotificationHandler(
      listener: CoreNoticeEar((n) {
        if (!_notices.isClosed) _notices.add(n);
      }),
    );
    final keys = _keys = CoreKeys(_client);
    _confirm = CoreConfirm(
      _client.getSessionVerificationController,
      id,
      _near,
    );
    if (!strict) _watch = keys.changes.listen((_) => unawaited(_keepStrict()));
    // opened files a crash may have left behind
    unawaited(
      Directory('${_place.folder}/$_slot/open')
          .delete(recursive: true)
          .then((_) {}, onError: (_) {}),
    );
    final chats = _chats = CoreChats(service.roomListService());
    final spaces = _spaces = CoreChats(service.roomListService(), spaces: true);
    _inside = CoreInside();
    await chats.open();
    await spaces.open();
    final statuses = _statuses = CoreStatuses(
      _client,
      id,
      () => {
        for (final c in chats.all)
          if (c.direct && !c.invited) ?c.person,
      },
      load: () => _place.vault.read('$_key.statuses'),
      save: (s) => _place.vault.write('$_key.statuses', s),
    );
    await statuses.open();
    final tags = _tags = CoreTags(
      _client,
      id,
      () => chats.all,
      load: () => _place.vault.read('$_key.tags'),
      save: (s) => _place.vault.write('$_key.tags', s),
    );
    await tags.open();
    // someone new to share them with
    _people = chats.changes.listen((_) {
      statuses.soon();
      tags.soon();
    });
    await service.start();
    unawaited(_rest());
  }

  Future<void> _keepStrict() async {
    if (!turnsStrict) return;
    unawaited(_watch?.cancel());
    await _change(_place, (kept) => {...kept, 'strict': true});
  }

  /// One change after the other, so that none undoes another.
  static Future<void> _line = Future.value();
  static Future<void> _change(
    CorePlace place,
    Map<String, Object?>? Function(Map<String, Object?> kept) to,
  ) => _line = _line.then((_) async {
    try {
      final kept = await place.vault.read(_key);
      if (kept == null) return;
      final next = to(jsonDecode(kept) as Map<String, Object?>);
      next == null
          ? await place.vault.delete(_key)
          : await place.vault.write(_key, jsonEncode(next));
    } catch (_) {
      // the next change tries again
    }
  });

  /// What the first list doesn't need: mutes, and what's in the spaces.
  Future<void> _rest() async {
    try {
      final settings = await _client.getNotificationSettings();
      if (_syncs.isClosed) return settings.dispose();
      _settings = settings..setDelegate(delegate: this);
      _chats?.know(settings);
      _spaces?.know(settings);
    } catch (_) {
      // nothing is shown as muted then
    }
    try {
      await _inside?.open(_client);
    } catch (_) {
      // the chats in spaces show in the list instead
    }
  }

  /// A mute changed, here or on another device.
  @override
  void settingsDidChange() {
    if (_syncs.isClosed) return;
    _chats?.again();
    _spaces?.again();
  }

  rust.Room _room(String id) =>
      _client.getRoom(roomId: id) ?? (throw StateError('No chat $id'));

  Future<T> _do<T>(Future<T> Function() work) async {
    try {
      return await work();
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  /// Accepts an invite.
  Future<void> accept(String chatId) => _do(() => _room(chatId).join());

  /// Leaves a chat, or turns an invite down.
  Future<void> leave(String chatId) => _do(() async {
    final room = _room(chatId);
    await room.leave();
    try {
      await room.forget();
    } catch (_) {
      // left is what counts
    }
  });

  Future<void> pin(String chatId, bool on) => _do(() async {
    await _room(chatId).setIsFavourite(isFavourite: on, tagOrder: null);
    _again(chatId);
  });

  Future<void> archive(String chatId, bool on) => _do(() async {
    await _room(chatId).setIsLowPriority(isLowPriority: on, tagOrder: null);
    _again(chatId);
  });

  Future<void> mute(String chatId, bool on) => _do(() async {
    final settings = _settings ??= await _client.getNotificationSettings();
    on
        ? await settings.setRoomNotificationMode(
            roomId: chatId,
            mode: rust.RoomNotificationMode.mute,
          )
        : await settings.restoreDefaultRoomNotificationMode(roomId: chatId);
    _again(chatId);
  });

  /// A space and every chat of yours in it.
  Future<void> muteSpace(String spaceId, bool on) async {
    for (final c in chats.all) {
      if (inside.of(spaceId).contains(c.id) && c.muted != on) {
        await mute(c.id, on);
      }
    }
    await mute(spaceId, on);
  }

  void _again(String id) {
    _chats?.again(id);
    _spaces?.again(id);
  }

  /// Whether others hear that you've read something. The app's own setting.
  bool openly = true;

  /// Whether new chats with someone get a new key for every message. The
  /// app's own setting.
  bool strictly = false;

  Future<void> _strict(String chatId) async {
    try {
      final room = await _client.awaitRoomRemoteEcho(roomId: chatId);
      await room.sendStateEventRaw(
        eventType: 'm.room.encryption',
        stateKey: '',
        content: jsonEncode({
          'algorithm': 'm.megolm.v1.aes-sha2',
          'rotation_period_ms': 5 * 60 * 1000,
          'rotation_period_msgs': 1,
        }),
      );
      // it counts once it came back from the server
      for (var i = 0; i < 25; i++) {
        final now = await states(chatId, 'm.room.encryption');
        if (now.firstOrNull?.content['rotation_period_msgs'] == 1) return;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    } catch (_) {
      // still encrypted, with the usual keys
    }
  }

  Future<void> markRead(String chatId) => _do(() async {
    final room = _room(chatId);
    await room.setUnreadFlag(newValue: false);
    await room.markAsRead(
      receiptType: openly
          ? rust.ReceiptType.read
          : rust.ReceiptType.readPrivate,
    );
    await room.markAsRead(receiptType: rust.ReceiptType.fullyRead);
    _again(chatId);
  });

  /// A quick answer from the list, without opening the chat.
  Future<void> say(String chatId, String text) async {
    final m = await messages(chatId);
    try {
      await m.send(text);
      await m.read(openly: openly);
    } finally {
      m.close();
    }
  }

  /// People on the server whose name or id has these words in it.
  Future<List<CorePerson>> people(String words) => _do(() async {
    final found = await _client.searchUsers(searchTerm: words, limit: 20);
    return [for (final p in found.results) CorePerson._(p)];
  });

  /// Someone by their full id. Fails when there's no such person.
  Future<CorePerson> person(String id) =>
      _do(() async => CorePerson._(await _client.getProfile(userId: id)));

  /// The chat you have with someone, or a new one.
  Future<String> chatWith(String id) => _do(
    () async => _client.getDmRoom(userId: id)?.id() ?? await newChat(people: [id]),
  );

  /// A group. Public ones can be found and joined by anyone and aren't
  /// encrypted; [address] is the part before the server's name.
  Future<String> newGroup({
    required String name,
    List<String> people = const [],
    String? address,
  }) => _do(
    () => _client.createRoom(
      request: rust.CreateRoomParameters(
        name: name,
        isEncrypted: address == null,
        visibility: address == null
            ? rust.PrivateRoomVisibility()
            : rust.PublicRoomVisibility(),
        preset: address == null
            ? rust.RoomPreset.privateChat
            : rust.RoomPreset.publicChat,
        invite: people,
        canonicalAlias: address,
      ),
    ),
  );

  /// A space with its first channel, "general".
  Future<String> newSpace({
    required String name,
    List<String> people = const [],
    String? address,
  }) => _do(() async {
    final id = await _client.createRoom(
      request: rust.CreateRoomParameters(
        name: name,
        isEncrypted: false,
        isSpace: true,
        visibility: address == null
            ? rust.PrivateRoomVisibility()
            : rust.PublicRoomVisibility(),
        preset: address == null
            ? rust.RoomPreset.privateChat
            : rust.RoomPreset.publicChat,
        invite: people,
        canonicalAlias: address,
      ),
    );
    try {
      // only admins write into the space itself. Not when creating it: that
      // would replace the server's own list of who's an admin
      final room = await _client.awaitRoomRemoteEcho(roomId: id);
      await room.applyPowerLevelChanges(
        changes: base.RoomPowerLevelChanges(eventsDefault: 100),
      );
    } catch (_) {
      // it still works, only looser
    }
    try {
      await newChannel(id, 'general', people: people);
    } catch (_) {
      // the space is there; a channel can be added by hand
    }
    return id;
  });

  /// A channel in a space. In a private space it's encrypted and everyone in
  /// the space can join; in a public one anyone can. [voice]: for talking.
  Future<String> newChannel(
    String spaceId,
    String name, {
    List<String> people = const [],
    bool voice = false,
  }) => _do(() async {
    final space = await _client.awaitRoomRemoteEcho(roomId: spaceId);
    final open = space.isPublic() ?? false;
    // the library can't say what a room is for
    final id = voice
        ? await _server.newRoom({
            'name': name,
            'creation_content': {'type': CorePlaceRoom.voiceType},
            'preset': open ? 'public_chat' : 'private_chat',
            'invite': people,
            'initial_state': [
              if (!open) ...[
                {
                  'type': 'm.room.encryption',
                  'state_key': '',
                  'content': {'algorithm': 'm.megolm.v1.aes-sha2'},
                },
                {
                  'type': 'm.room.join_rules',
                  'state_key': '',
                  'content': {
                    'join_rule': 'restricted',
                    'allow': [
                      {'type': 'm.room_membership', 'room_id': spaceId},
                    ],
                  },
                },
              ],
            ],
          })
        : await _client.createRoom(
      request: rust.CreateRoomParameters(
        name: name,
        isEncrypted: !open,
        visibility: rust.PrivateRoomVisibility(),
        preset: open
            ? rust.RoomPreset.publicChat
            : rust.RoomPreset.privateChat,
        invite: people,
        joinRuleOverride: open
            ? null
            : rust.RestrictedJoinRule([
                rust.RoomMembershipAllowRule(spaceId),
              ]),
      ),
    );
    await _client.awaitRoomRemoteEcho(roomId: id);
    await addToSpace(spaceId, id);
    return id;
  });

  /// Puts a chat you have into a space.
  Future<void> addToSpace(String spaceId, String chatId) => _do(() async {
    // our server knows the way to both
    final via = jsonEncode({
      'via': [_client.userIdServerName()],
    });
    await _room(spaceId).sendStateEventRaw(
      eventType: 'm.space.child',
      stateKey: chatId,
      content: via,
    );
    try {
      await _room(chatId).sendStateEventRaw(
        eventType: 'm.space.parent',
        stateKey: spaceId,
        content: via,
      );
    } catch (_) {
      // not an admin of the chat: the space's side is what counts
    }
  });

  /// Joins by address (#name:server) or id. [servers] help to find it.
  Future<({String id, bool space})> join(
    String address, [
    List<String> servers = const [],
  ]) => _do(() async {
    final room = await _client.joinRoomByIdOrAlias(
      roomIdOrAlias: address,
      serverNames: servers,
    );
    return (id: room.id(), space: room.isSpace());
  });

  /// Asks to be let in.
  Future<void> knock(String address, [List<String> servers = const []]) =>
      _do(() => _client.knock(
        roomIdOrAlias: address,
        reason: null,
        serverNames: servers,
      ));

  /// What's in a space, also the chats you're not in.
  Future<List<CorePlaceRoom>> lookInside(String spaceId) =>
      _do(() => CoreInside.look(_client, spaceId));

  /// Public groups and spaces on a server (yours when null).
  Future<CoreDirectory> directory({String? server, String words = ''}) =>
      _do(() => CoreDirectory.open(_client, server: server, words: words));

  /// Who may do what in a chat.
  Future<CoreLaws> laws(String chatId) async => CoreLaws.read(
    laws: await states(chatId, CoreLaws.type),
    made: await states(chatId, 'm.room.create'),
    me: id,
  );

  /// Lets everybody in a group join its call, before you start one. Servers
  /// only let moderators do it at first. Someone's own choice stays.
  Future<void> openCalls(String chatId) async {
    const type = CoreCallSeat.type;
    final l = await laws(chatId);
    if (l.need(type) == 0 || l.has(type)) return;
    final to = l.change(type, 0);
    if (to != null) await setState(chatId, CoreLaws.type, to);
  }

  /// Sends someone out; they can be invited again. [ban]: they can't.
  Future<void> removePerson(String chatId, String person, {bool ban = false}) =>
      _do(
        () => ban
            ? _room(chatId).banUser(userId: person, reason: null)
            : _room(chatId).kickUser(userId: person, reason: null),
      );

  /// Ends a group: nobody can come in, everyone is sent out, you leave last.
  /// Gives how many couldn't be sent out (as high up as you).
  Future<int> endGroup(String chatId) async {
    await closeUp(chatId);
    final l = await laws(chatId);
    var left = 0;
    for (final p in [...await members(chatId), ...await invited(chatId)]) {
      if (p.id == id) continue;
      try {
        if (!l.above(p.id)) throw StateError('the same role');
        await removePerson(chatId, p.id);
      } catch (_) {
        left++;
      }
    }
    await leave(chatId);
    return left;
  }

  Future<void> unban(String chatId, String person) =>
      _do(() => _room(chatId).unbanUser(userId: person, reason: null));

  /// Who was banned from a chat.
  Future<List<CorePerson>> banned(String chatId) => _members(
    chatId,
    (m) => m.membership is rust.BanMembershipState,
  );

  /// Who was asked and hasn't come yet.
  Future<List<CorePerson>> invited(String chatId) => _members(
    chatId,
    (m) => m.membership is rust.InviteMembershipState,
  );

  Future<void> invite(String chatId, String person) =>
      _do(() => _room(chatId).inviteUserById(userId: person));

  Future<void> renameChat(String chatId, String name) =>
      _do(() => _room(chatId).setName(name: name));

  Future<void> setChatTopic(String chatId, String topic) =>
      _do(() => _room(chatId).setTopic(topic: topic));

  /// A group's new picture, or none.
  Future<void> setChatPicture(
    String chatId,
    Uint8List? data, {
    String type = 'image/jpeg',
  }) => _do(
    () => data == null
        ? _room(chatId).removeAvatar()
        : _room(chatId).uploadAvatar(
            mimeType: type,
            data: data,
            mediaInfo: null,
          ),
  );

  /// A public chat's address (#name:server), if it has one.
  String? address(String chatId) =>
      _client.getRoom(roomId: chatId)?.canonicalAlias();

  /// Anyone can find it as [name] and come in.
  Future<void> openUp(String chatId, String name) => _do(() async {
    final room = _room(chatId);
    final to = '#$name:${id.substring(id.indexOf(':') + 1)}';
    if (room.canonicalAlias() != to) {
      await room.publishRoomAliasInRoomDirectory(alias: to);
      await room.updateCanonicalAlias(alias: to, altAliases: const []);
    }
    await setState(chatId, 'm.room.join_rules', {'join_rule': 'public'});
    await room.updateRoomVisibility(visibility: rust.PublicRoomVisibility());
  });

  /// Only who's invited can come in.
  Future<void> closeUp(String chatId) => _do(() async {
    await setState(chatId, 'm.room.join_rules', {'join_rule': 'invite'});
    await _room(
      chatId,
    ).updateRoomVisibility(visibility: rust.PrivateRoomVisibility());
  });

  /// Who's in a chat or space.
  Future<List<CorePerson>> members(String chatId) =>
      _members(chatId, (m) => m.membership is rust.JoinMembershipState);

  Future<List<CorePerson>> _members(
    String chatId,
    bool Function(rust.RoomMember) which,
  ) => _do(() async {
    final all = await _room(chatId).members();
    final out = <CorePerson>[];
    for (;;) {
      final some = all.nextChunk(chunkSize: 200);
      if (some == null || some.isEmpty) break;
      out.addAll([
        for (final m in some)
          if (which(m))
            CorePerson(id: m.userId, name: m.displayName, picture: m.avatarUrl),
      ]);
    }
    all.dispose();
    return out;
  });

  @override
  void onUpdate(rust.SyncServiceState state) {
    _sync = switch (state) {
      rust.SyncServiceState.idle => CoreSync.starting,
      rust.SyncServiceState.running => CoreSync.online,
      rust.SyncServiceState.offline => CoreSync.offline,
      rust.SyncServiceState.terminated ||
      rust.SyncServiceState.error => CoreSync.stopped,
    };
    if (_syncs.isClosed) return;
    _syncs.add(_sync);
    online.turned();
    _tellThere();
    // sending stops at the first lost connection; now it may go on
    if (_sync == CoreSync.online) unawaited(_sendWaiting());
  }

  /// Sending stopped in a chat. When only the connection hiccuped, the sync
  /// may never notice, so it's tried again shortly.
  @override
  void onError(String roomId, rust.ClientException error) {
    if (_sync != CoreSync.online || _syncs.isClosed) return;
    if (_retry?.isActive ?? false) return;
    _retry = Timer(const Duration(seconds: 5), _sendWaiting);
  }

  Timer? _there;

  /// The new kind of sync doesn't tell others you're there, so Keepr does,
  /// as long as it's in front and connected.
  void _tellThere() {
    _there?.cancel();
    _there = null;
    if (_sync != CoreSync.online || !_front) return;
    Future<void> tell() async {
      try {
        await _server.here();
      } catch (_) {
        // others don't see it then; the next round tries again
      }
    }

    unawaited(tell());
    _there = Timer.periodic(const Duration(seconds: 25), (_) => tell());
  }

  Future<void> _sendWaiting() async {
    try {
      await _client.enableAllSendQueues(enable: true);
    } catch (_) {
      // closed meanwhile
    }
  }

  /// Keepr went to the background.
  Future<void> pause() async {
    _behind(false);
    await _service?.stop();
  }

  /// Not in front any more, but messages go on coming in to be told about.
  void stay() => _behind(false);

  bool _front = true;
  void _behind(bool front) {
    _front = front;
    if (_syncs.isClosed) return;
    online.turned();
    _tellThere();
  }

  /// Keepr is in front again.
  Future<void> resume() async {
    _behind(true);
    await _service?.start();
  }

  /// Opens a chat's messages. Close them when the screen goes.
  Future<CoreMessages> messages(
    String chatId, {
    CoreView view = CoreView.chat,
    String? at,
  }) async {
    try {
      final room = _client.getRoom(roomId: chatId);
      if (room == null) throw StateError('No chat $chatId');
      return await CoreMessages.open(room, view: view, at: at);
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  /// A small version of a picture (mxc://…).
  Future<Uint8List> picture(String url, int size) =>
      _client.getMediaThumbnail(
        mediaSource: rust.MediaSource.fromUrl(url: url),
        width: size,
        height: size,
      );

  /// Every thread of a chat, the newest first, without opening it.
  Future<List<CoreThread>> threads(String chatId) async =>
      CoreRoom.threadsOf(_room(chatId));

  /// A chat being looked at: it's kept fully up to date meanwhile.
  CoreRoom open(String chatId) {
    _looked = chatId;
    unawaited(_follow().then((_) {}, onError: (_) {}));
    return CoreRoom(_room(chatId));
  }

  /// The chat being looked at, and the one a comparison goes through. The
  /// others only get their newest message.
  String? _looked, _compared;

  Future<void> _follow() async => _service
      ?.roomListService()
      .setRoomSubscriptions(roomIds: {?_looked, ?_compared}.toList());

  Future<void> _near(String person, {required bool make}) async {
    _compared = make
        ? await chatWith(person)
        : _client.getDmRoom(userId: person)?.id();
    await _follow();
  }

  /// A photo or video as a picture, no larger than [px]. The whole photo
  /// when [px] is null.
  /// A web page's title, words and picture, asked by your server (og:…).
  Future<Map<String, Object?>> linkPreview(String url, DateTime at) => _do(
    () async {
      final raw = await _client.getUrlPreview(
        url: url,
        ts: at.millisecondsSinceEpoch,
      );
      final j = raw == null ? null : jsonDecode(raw);
      return j is Map<String, Object?> ? j : const {};
    },
  );

  /// Something kept with your account, for all your devices.
  Future<Map<String, Object?>?> kept(String type) => _do(() async {
    final raw = await _client.accountData(eventType: type);
    final j = raw == null ? null : jsonDecode(raw);
    return j is Map<String, Object?> ? j : null;
  });

  /// Keeps something with your account, in place of what was there.
  Future<void> keep(String type, Map<String, Object?> what) => _do(
    () => _client.setAccountData(eventType: type, content: jsonEncode(what)),
  );

  /// A group's sticker packs by key, whichever name they're kept under.
  Future<Map<String, ({String type, CorePack pack})>> packs(
    String chatId,
  ) async => {
    for (final type in const [CorePack.newGroupType, CorePack.groupType])
      for (final s in await states(chatId, type))
        // an emptied one is a deleted one
        if (s.content['images'] is Map)
          s.key: (type: type, pack: CorePack(s.content)),
  };

  /// Puts a picture on your server, for anyone to see. Gives its address.
  Future<String> upload(Uint8List data, String mime) => _do(
    () => _client.uploadMedia(mimeType: mime, data: data, progressWatcher: null),
  );

  /// A picture as it was put there.
  Future<Uint8List> whole(String url) => _do(
    () => _client.getMediaContent(
      mediaSource: rust.MediaSource.fromUrl(url: url),
      progressWatcher: null,
    ),
  );

  /// The largest file your server takes, or null when it doesn't say.
  Future<int?> biggest() async {
    try {
      return _biggest ??= await _client.getMaxMediaUploadSize();
    } catch (_) {
      return null;
    }
  }

  int? _biggest;

  /// Whether someone else is writing in a chat, for as long as it's listened
  /// to.
  Stream<bool> typing(String chatId) {
    rust.TaskHandle? ear;
    late final StreamController<bool> c;
    c = StreamController<bool>(
      onListen: () => ear = _client
          .getRoom(roomId: chatId)
          ?.subscribeToTypingNotifications(
            listener: CoreTypingEar((ids) {
              if (!c.isClosed) c.add(ids.isNotEmpty);
            }),
          ),
      onCancel: () {
        ear?.cancel();
        unawaited(c.close());
      },
    );
    return c.stream;
  }

  /// Sends something of Keepr's own at once (it doesn't wait for a
  /// connection). Gives back its id.
  Future<String> post(
    String chatId,
    Map<String, Object?> content, {
    String type = 'm.room.message',
  }) => _do(
    () => _room(chatId).sendRaw(eventType: type, content: jsonEncode(content)),
  );

  /// One message as it was sent, opened: `{type, sender, content, …}`.
  Future<Map<String, Object?>> look(String chatId, String id) => _do(() async {
    final j = jsonDecode(await _room(chatId).loadOrFetchEventJson(eventId: id));
    return j as Map<String, Object?>;
  });

  /// Deletes a message for everyone, without the chat being open.
  Future<void> remove(String chatId, String id, {String? why}) =>
      _do(() => _room(chatId).redact(eventId: id, reason: why));

  /// Whether messages in a chat are encrypted.
  Future<bool> encrypted(String chatId) => _do(
    () async =>
        (await _room(chatId).latestEncryptionState()).name == 'encrypted',
  );

  /// What's set in a chat, by type.
  Future<List<CoreState>> states(String chatId, String type) => _do(
    () async => coreStates(
      await _room(chatId).stateEvents(
        eventType: events.stateEventTypeFromString(s: type),
      ),
    ),
  );

  Future<void> setState(
    String chatId,
    String type,
    Map<String, Object?> content, {
    String key = '',
  }) => _do(
    () => _room(chatId).sendStateEventRaw(
      eventType: type,
      stateKey: key,
      content: jsonEncode(content),
    ),
  );

  /// The devices of a person, as far as they're known here.
  Future<List<CoreDevice>> devices(String person) => _do(
    () async => [
      for (final d
          in await _client.encryption().knownDevices(userId: person))
        CoreDevice(
          id: d.deviceId,
          name: d.name,
          key: d.ed25519Key,
          blocked: d.isBlocked,
        ),
    ],
  );

  /// Signs flat content with this device's key, the way Matrix signs JSON:
  /// its fields in order, without spaces.
  Future<Map<String, Object?>> signed(Map<String, Object?> content) => _do(
    () async {
      final all = jsonDecode(
        await _client.encryption().signMessage(message: _flat(content)),
      ) as Map<String, Object?>;
      // only the device's own, not the account's
      final name = 'ed25519:$device';
      return {
        ...content,
        'signatures': {
          id: {name: (all[id]! as Map)[name]},
        },
      };
    },
  );

  static String _flat(Map<String, Object?> content) => jsonEncode({
    for (final k in content.keys.toList()..sort())
      if (k != 'signatures' && k != 'unsigned') k: content[k],
  });

  /// Whether [content] was [signed] by a device whose key is [key].
  bool checkSigned(
    Map<String, Object?> content,
    String person,
    String device,
    String key,
  ) {
    final all = content['signatures'];
    final theirs = all is Map ? all[person] : null;
    final s = theirs is Map ? theirs['ed25519:$device'] : null;
    return s is String &&
        _client.encryption().verifyMessage(
          message: _flat(content),
          key: key,
          signature: s,
        );
  }

  /// Sends a message on to another chat. False when it can't be sent on.
  Future<bool> forward(CoreMessage m, String chatId) async {
    final to = await messages(chatId);
    try {
      return await to.forward(m);
    } finally {
      to.close();
    }
  }

  Future<Uint8List> media(CoreMedia m, {int? px}) => _do(() {
    if (px == null) {
      return _client.getMediaContent(
        mediaSource: m.source,
        progressWatcher: null,
      );
    }
    final small = m.small;
    return small != null
        ? _client.getMediaContent(mediaSource: small, progressWatcher: null)
        : _client.getMediaThumbnail(
            mediaSource: m.source,
            width: px,
            height: px,
          );
  });

  /// What this account takes on the phone, in bytes: opened media, and
  /// everything else (messages, keys, chats).
  Future<({int media, int rest})> stored() => _do(() async {
    final s = await _client.getStoreSizes();
    return (
      media: s.mediaStore ?? 0,
      rest:
          (s.cryptoStore ?? 0) +
          (s.stateStore ?? 0) +
          (s.eventCacheStore ?? 0),
    );
  });

  /// How much opened media stays on the phone, and for how long; 0 is no
  /// limit. The library has limits of its own (400 MB, 60 days) until this is
  /// called. What's over the limits goes once a day, or [now].
  Future<void> keepMedia({
    required int megabytes,
    required int days,
    bool now = false,
  }) => _do(() async {
    MediaRetentionPolicy limits(Duration often) =>
        MediaRetentionPolicy(
          maxCacheSize: megabytes <= 0 ? null : megabytes << 20,
          maxFileSize: 100 << 20,
          lastAccessExpiry: days <= 0 ? null : Duration(days: days),
          cleanupFrequency: often,
        );
    // it cleans up when it's told the limits, if it's time to
    if (now) {
      await _client.setMediaRetentionPolicy(policy: limits(Duration.zero));
    }
    await _client.setMediaRetentionPolicy(
      policy: limits(const Duration(days: 1)),
    );
  });

  /// Opened media goes; it loads again when it's shown. Set the limits again
  /// afterwards ([keepMedia]).
  Future<void> emptyMedia() => _do(() async {
    await _client.setMediaRetentionPolicy(
      policy: MediaRetentionPolicy(
        maxCacheSize: 0,
        cleanupFrequency: Duration.zero,
      ),
    );
    // that happens on the side: wait until it's done
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final size = (await _client.getStoreSizes()).mediaStore ?? 0;
      if (size < 1 << 19) break;
    }
  });

  /// The file of a message that was looked up by itself ([look]).
  Future<Uint8List> fileOf(Map<String, Object?> content) => _do(() {
    final locked = content['file'];
    return _client.getMediaContent(
      mediaSource: rust.MediaSource.fromJson(
        json: jsonEncode(
          locked == null ? {'url': content['url']} : {'file': locked},
        ),
      ),
      progressWatcher: null,
    );
  });

  /// The file itself, to play, share or save. Close it when done.
  Future<CoreFile> mediaFile(CoreMedia m) => _do(() async {
    final folder = Directory('${_place.folder}/$_slot/open');
    await folder.create(recursive: true);
    return CoreFile(
      await _client.getMediaFile(
        mediaSource: m.source,
        filename: m.name,
        mimeType: m.mime ?? 'application/octet-stream',
        useCache: true,
        tempDir: folder.path,
        progressWatcher: null,
      ),
    );
  });

  /// Starts an encrypted chat with people.
  Future<String> newChat({String? name, required List<String> people}) async {
    final id = await _client.createRoom(
        request: rust.CreateRoomParameters(
          name: name,
          isEncrypted: true,
          isDirect: people.length == 1,
          visibility: rust.PrivateRoomVisibility(),
          preset: rust.RoomPreset.trustedPrivateChat,
          invite: people,
        ),
      );
    // before the first message: its key is made with what's set then
    if (strictly && people.length == 1) await _strict(id);
    return id;
  }

  void _stop() {
    _chats?.close();
    _spaces?.close();
    _inside?.close();
    _keys?.close();
    _confirm?.close();
    _people?.cancel();
    _statuses?.close();
    _tags?.close();
    _calls?.close();
    online.close();
    _there?.cancel();
    _settings?.setDelegate(delegate: null);
    _state?.cancel();
    _sendErrors?.cancel();
    _ear?.cancel();
    _news.close();
    _notices.close();
    _looker?.dispose();
    _retry?.cancel();
  }

  Future<CoreTrust> trust(String person) => _do(() async {
    final it = await _client.encryption().userIdentity(
      userId: person,
      fallbackToServer: true,
    );
    final trust = CoreTrust(
      confirmed:
          (it?.isVerified() ?? false) ||
          (confirm.fresh.contains(person) &&
              !(it?.hasVerificationViolation() ?? false)),
      changed: it?.hasVerificationViolation() ?? false,
      unsure: await _unsure(person),
    );
    it?.dispose();
    return trust;
  });

  Future<int> _unsure(String person) async => [
    for (final d in await _client.encryption().knownDevices(userId: person))
      // blocked ones get nothing, so they're dealt with
      if (!d.isBlocked && !d.isConfirmed) d,
  ].length;

  /// The other people in an encrypted chat with a device they haven't
  /// confirmed as theirs.
  Future<List<CorePerson>> strangers(String chatId) async {
    if (!await encrypted(chatId)) return const [];
    final out = <CorePerson>[];
    for (final p in await members(chatId)) {
      if (p.id != id && await _do(() => _unsure(p.id)) > 0) out.add(p);
    }
    return out;
  }

  /// People whose messages and invites don't reach you.
  Future<Set<String>> blocked() => _do(() async {
    final known = {...await _client.ignoredUsers()};
    // the server's word on a change made here can take a while
    for (final e in _blocks.entries) {
      e.value ? known.add(e.key) : known.remove(e.key);
    }
    return known;
  });
  final _blocks = <String, bool>{};

  Future<void> block(String person, bool on) => _do(() async {
    await (on
        ? _client.ignoreUser(userId: person)
        : _client.unignoreUser(userId: person));
    _blocks[person] = on;
  });

  /// How many groups you're both in, from what this phone knows.
  Future<int> groupsWith(String person) => _do(() async {
    var n = 0;
    for (final c in chats.all) {
      if (c.direct || c.invited) continue;
      final all = await _client.getRoom(roomId: c.id)?.membersNoSync();
      if (all == null) continue;
      for (;;) {
        final some = all.nextChunk(chunkSize: 500);
        if (some == null || some.isEmpty) break;
        if (some.any(
          (m) =>
              m.userId == person && m.membership is rust.JoinMembershipState,
        )) {
          n++;
          break;
        }
      }
      all.dispose();
    }
    return n;
  });

  /// Your name and picture, as the server has them.
  Future<CorePerson> me() =>
      _do(() async => CorePerson._(await _client.getProfile(userId: id)));

  Future<void> rename(String name) =>
      _do(() => _client.setDisplayName(name: name));

  /// Your new picture, or none.
  Future<void> setPicture(Uint8List? data, {String type = 'image/jpeg'}) =>
      _do(
        () => data == null
            ? _client.removeAvatar()
            : _client.uploadAvatar(mimeType: type, data: data),
      );

  CoreServer get _server {
    final s = _client.session();
    return CoreServer(
      address: s.homeserverUrl,
      token: () => _client.session().accessToken,
      // anything the library has to ask the server for renews it
      renew: () async {
        await _client.searchUsers(searchTerm: s.userId, limit: 1);
      },
      user: s.userId,
    );
  }

  /// A one-time code to sign in another device with. The server may want the
  /// [password] first, or not allow it at all ([CoreTrouble.elsewhere]).
  Future<({Uri link, Duration time})> loginCode({String? password}) =>
      _do(() async {
        final got = await _server.code(password: password);
        return (
          link: Uri(
            scheme: 'keepr',
            host: 'login',
            queryParameters: {
              'hs': _client.session().homeserverUrl,
              'token': got.code,
            },
          ),
          time: got.time,
        );
      });

  /// Everywhere this account is signed in: this device, then the last used.
  Future<List<CoreSignIn>> signIns() => _do(() async {
    final all = await _server.signIns();
    final known = {
      for (final d in await _client.encryption().knownDevices(userId: id))
        d.deviceId: d.isConfirmed,
    };
    final out = [
      for (final d in all)
        CoreSignIn(
          id: d.id,
          name: d.name,
          seen: d.seen,
          here: d.id == device,
          confirmed: d.id == device ? keys.confirmed : known[d.id] ?? false,
        ),
    ];
    return [...out.where((d) => d.here), ...out.where((d) => !d.here)];
  });

  Future<void> renameSignIn(String device, String name) =>
      _do(() => _server.rename(device, name));

  /// Signs other devices out. The server may want the [password]
  /// ([CoreTrouble.needsPassword]).
  Future<void> endSignIns(List<String> devices, {String? password}) =>
      _do(() => _server.signOut(devices, password: password));

  Future<void> changePassword({
    required String now,
    required String next,
    required bool signOutOthers,
  }) => _do(
    () => _server.changePassword(
      now: now,
      next: next,
      signOutOthers: signOutOthers,
    ),
  );

  /// Looks a message up to tell about it: from a push, or because it couldn't
  /// be read at first. [quiet]: the rules say no, or it's gone.
  Future<({CoreNotice? notice, bool quiet})> notice(
    String chat,
    String event,
  ) => _do(() async {
    final looker = _looker ??= await _client.notificationClient(
      processSetup: rust.SingleProcessNotificationProcessSetup(_service!),
    );
    final got = await looker.getNotification(roomId: chat, eventId: event);
    if (got is! rust.EventNotificationStatus) {
      return (
        notice: null,
        quiet: got is! rust.EventNotFoundNotificationStatus,
      );
    }
    final n = CoreNotice.from(got.item, chat);
    return (notice: n, quiet: n == null);
  });

  /// Has the server send a wake-up for new messages to [gateway], for [key].
  /// It says only which message, never what's in it.
  Future<void> pushTo({
    required String gateway,
    required String key,
    required String app,
    required String device,
  }) => _do(
    () => _client.setPusher(
      identifiers: rust.PusherIdentifiers(pushkey: key, appId: app),
      kind: rust.HttpPusherKind(
        rust.HttpPusherData(url: gateway, format: rust.PushFormat.eventIdOnly),
      ),
      appDisplayName: 'Keepr',
      deviceDisplayName: device,
      profileTag: null,
      lang: 'en',
      append: true,
    ),
  );

  Future<void> pushNoMore({required String key, required String app}) => _do(
    () => _client.deletePusher(
      identifiers: rust.PusherIdentifiers(pushkey: key, appId: app),
    ),
  );

  /// Where the server sends its wake-ups.
  Future<List<({String app, String key, String? gateway})>> pushers() =>
      _do(() => _server.pushers());

  /// What notifies you, on all your devices.
  Future<List<CoreRule>> rules() => _do(() => _server.rules());

  Future<void> setRules(Iterable<CoreRule> some, bool on) => _do(() async {
    final server = _server;
    for (final r in some) {
      if (r.on != on) await server.setRule(r, on);
    }
  });

  Future<void> dropRule(CoreRule r) => _do(() => _server.dropRule(r));

  Future<List<CoreAddress>> addresses() => _do(() => _server.addresses());

  Future<String> writeEmail(String email, String secret) =>
      _do(() => _server.writeEmail(email, secret));

  Future<void> addEmail(String sid, String secret, {String? password}) =>
      _do(() => _server.addEmail(sid, secret, password: password));

  Future<void> dropAddress(CoreAddress a) =>
      _do(() => _server.dropAddress(a));

  /// Closes the account for good: nobody can sign in with it or take its name
  /// again. [signOut] comes after it, to clean up here.
  Future<void> end({String? password}) =>
      _do(() => _server.end(password: password));

  /// The account's and this device's public key, to compare by reading them
  /// out.
  Future<({String? account, String? device})> publicKeys() => _do(() async {
    final keys = _client.encryption();
    final me = await keys.userIdentity(userId: id, fallbackToServer: false);
    final got = (account: me?.masterKey(), device: await keys.ed25519Key());
    me?.dispose();
    return got;
  });

  /// The server's own page for the account, where it has one.
  Future<Uri?> accountPage() => _do(() => _server.page());

  /// Closes everything; the account stays signed in.
  Future<void> close() async {
    _stop();
    await _watch?.cancel();
    await _service?.stop();
    await _syncs.close();
    _client.dispose();
  }

  /// Signs out and removes everything this account kept on the phone.
  Future<void> signOut() async {
    _stop();
    await _watch?.cancel();
    await _service?.stop();
    try {
      await _client.logout();
    } catch (e) {
      // offline or signed out elsewhere: still leaves this phone
      if (CoreProblem.from(e).kind == CoreTrouble.other) rethrow;
    } finally {
      await _syncs.close();
      _client.dispose();
      await _change(_place, (_) => null);
      await _place.vault.delete(_key);
      await _place.vault.delete('$_key.statuses');
      await _place.vault.delete('$_key.tags');
      await _clear(_place, _slot);
    }
  }
}
