// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_chats.dart';
import 'core_library.dart';
import 'core_messages.dart';
import 'core_problem.dart';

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

/// A signed-in account.
class CoreAccount
    implements rust.SyncServiceStateObserver, rust.SendQueueRoomErrorListener {
  static const _key = 'keepr.core.account';

  final rust.Client _client;
  final CorePlace _place;
  final String _slot;
  final _syncs = StreamController<CoreSync>.broadcast();
  rust.SyncService? _service;
  rust.TaskHandle? _state;
  rust.TaskHandle? _sendErrors;
  Timer? _again;
  CoreChats? _chats;
  CoreSync _sync = CoreSync.starting;

  CoreAccount._(this._client, this._place, this._slot);

  String get id => _client.userId();
  CoreSync get sync => _sync;
  Stream<CoreSync> get syncs => _syncs.stream;
  CoreChats get chats => _chats!;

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
        (b) => b.serverNameOrHomeserverUrl(serverNameOrUrl: server),
      );
      onStep?.call(CoreStep.serverFound);
      await client.login(
        username: name,
        password: password,
        initialDeviceName: device,
        deviceId: null,
      );
      onStep?.call(CoreStep.signedIn);
      final s = client.session();
      await place.vault.write(
        _key,
        jsonEncode({
          'slot': slot,
          'key': base64Encode(key),
          'token': s.accessToken,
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
      final server = j['server'] as String;
      final version = rust.SlidingSyncVersion.values.byName(
        j['sync'] as String,
      );
      client = await _open(
        place,
        slot,
        base64Decode(j['key'] as String),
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
          userId: j['user'] as String,
          deviceId: j['device'] as String,
          homeserverUrl: server,
          slidingSyncVersion: version,
        ),
      );
      final account = CoreAccount._(client, place, slot);
      await account._start();
      return account;
    } catch (e, s) {
      // the account stays: the next try may work
      client?.dispose();
      Error.throwWithStackTrace(CoreProblem.from(e), s);
    }
  }

  /// Can this phone use [server]? Throws a [CoreProblem] when not. Nobody
  /// signs in.
  static Future<void> reach(CorePlace place, String server) async {
    const slot = 'reach';
    rust.Client? client;
    try {
      client = await _open(
        place,
        slot,
        _newKey(),
        (b) => b.serverNameOrHomeserverUrl(serverNameOrUrl: server),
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
    rust.ClientBuilder Function(rust.ClientBuilder) server,
  ) async {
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
        // keys and backup are step 5: nothing on the account changes before
        .autoEnableCrossSigning(autoEnableCrossSigning: false)
        .autoEnableBackups(autoEnableBackups: false)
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
    final chats = _chats = CoreChats(service.roomListService());
    await chats.open();
    await service.start();
  }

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
    // sending stops at the first lost connection; now it may go on
    if (_sync == CoreSync.online) unawaited(_sendWaiting());
  }

  /// Sending stopped in a chat. When only the connection hiccuped, the sync
  /// may never notice, so it's tried again shortly.
  @override
  void onError(String roomId, rust.ClientException error) {
    if (_sync != CoreSync.online || _syncs.isClosed) return;
    if (_again?.isActive ?? false) return;
    _again = Timer(const Duration(seconds: 5), _sendWaiting);
  }

  Future<void> _sendWaiting() async {
    try {
      await _client.enableAllSendQueues(enable: true);
    } catch (_) {
      // closed meanwhile
    }
  }

  /// Keepr went to the background.
  Future<void> pause() async => _service?.stop();

  /// Keepr is in front again.
  Future<void> resume() async => _service?.start();

  /// Opens a chat's messages. Close them when the screen goes.
  Future<CoreMessages> messages(String chatId) async {
    try {
      final room = _client.getRoom(roomId: chatId);
      if (room == null) throw StateError('No chat $chatId');
      return await CoreMessages.open(room);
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

  /// Starts an encrypted chat with people.
  Future<String> newChat({String? name, required List<String> people}) =>
      _client.createRoom(
        request: rust.CreateRoomParameters(
          name: name,
          isEncrypted: true,
          isDirect: people.length == 1,
          visibility: rust.PrivateRoomVisibility(),
          preset: rust.RoomPreset.trustedPrivateChat,
          invite: people,
        ),
      );

  /// Closes everything; the account stays signed in.
  Future<void> close() async {
    _chats?.close();
    _state?.cancel();
    _sendErrors?.cancel();
    _again?.cancel();
    await _service?.stop();
    await _syncs.close();
    _client.dispose();
  }

  /// Signs out and removes everything this account kept on the phone.
  Future<void> signOut() async {
    _chats?.close();
    _state?.cancel();
    _sendErrors?.cancel();
    _again?.cancel();
    await _service?.stop();
    try {
      await _client.logout();
    } catch (e) {
      // offline or signed out elsewhere: still leaves this phone
      if (CoreProblem.from(e).kind == CoreTrouble.other) rethrow;
    } finally {
      await _syncs.close();
      _client.dispose();
      await _place.vault.delete(_key);
      await _clear(_place, _slot);
    }
  }
}
