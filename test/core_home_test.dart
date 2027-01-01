// SPDX-License-Identifier: AGPL-3.0-or-later

// The home on the new engine, with made-up chats. With KEEPR_SHOTS set to a
// folder it also saves pictures of the screens there.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';
import 'package:vibe/vibe/chat/core_share_in.dart';
import 'package:vibe/vibe/chat/core_text_box.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'classic_look.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_swipe.dart' show VibePageTransitionsBuilder;
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_online.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_confirm.dart';
import 'package:vibe/core/core_directory.dart';
import 'package:vibe/core/core_inside.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_server.dart';
import 'package:vibe/core/core_sign_up.dart';
import 'package:vibe/core/core_status.dart';
import 'package:vibe/core/core_tags.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/home/core_first.dart';
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_home_rows.dart';
import 'package:vibe/vibe/home/core_packs_page.dart';
import 'package:vibe/vibe/home/core_space.dart';
import 'package:vibe/vibe/home/core_start.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/widgets/theme_builder.dart';

class _NoVault extends Fake implements CoreVault {}

/// A server that wants an invite code, and knows one password.
class _Doors extends CoreDoors {
  final CoreAccount account;
  final said = <String>[];
  _Doors(this.account)
    : super(CorePlace(folder: '/none', vault: _NoVault()));

  @override
  Future<({String address, bool password, bool page})> reach(
    String server,
  ) async => (address: 'https://$server', password: true, page: false);

  @override
  Future<void> make({
    required String address,
    required String name,
    required String password,
    required String email,
    required CoreSignUpAsks asks,
  }) async {
    if (name == 'taken') {
      throw const CoreProblem(CoreTrouble.nameTaken, '');
    }
    final code = await asks.code(again: false);
    if (code == null) throw const CoreProblem(CoreTrouble.cancelled, '');
    said.add('$name with $code at $address');
  }

  @override
  Future<CoreAccount> signIn({
    required String server,
    required String name,
    required String password,
    required bool fresh,
    void Function(CoreStep)? onStep,
  }) async {
    onStep?.call(CoreStep.serverFound);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (password == 'wrong') {
      throw const CoreProblem(CoreTrouble.wrongPassword, '');
    }
    said.add('$name in at $server${fresh ? ', new' : ''}');
    return account;
  }
}

class _Chats extends Fake implements CoreChats {
  final heard = StreamController<void>.broadcast();
  @override
  List<CoreChat> all;
  _Chats(this.all);
  @override
  Stream<void> get changes => heard.stream;
}

class _Keys extends Fake implements CoreKeys {
  final heard = StreamController<void>.broadcast();
  bool open;
  _Keys(this.open);
  @override
  bool get locked => !open;
  @override
  Stream<void> get changes => heard.stream;
  @override
  Future<void> unlock(String key) async {
    if (key != 'right') throw const CoreProblem(CoreTrouble.wrongKey, '');
    open = true;
    heard.add(null);
  }

  CoreRecovery at = CoreRecovery.ready;
  @override
  CoreRecovery get recovery => open ? at : CoreRecovery.locked;
  static const words = 'EsTc 9aQ1 bbLm 77xK pQr2 Zz8N hT4v kk3D m1Wq Uy6B e5Rs 2fGg';
  final done = <String>[];
  @override
  Future<String> create() async {
    done.add('create');
    return words;
  }

  @override
  Future<String> change() async {
    done.add('change');
    return words;
  }

  @override
  Future<String> startOver({
    String? password,
    Future<void> Function(Uri page)? open,
  }) async {
    if (password == null) {
      throw const CoreProblem(CoreTrouble.needsPassword, '');
    }
    if (password != 'right') {
      throw const CoreProblem(CoreTrouble.wrongPassword, '');
    }
    done.add('over');
    this.open = true;
    return words;
  }
}

class _Inside extends Fake implements CoreInside {
  final Map<String, Set<String>> map;
  _Inside(this.map);
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Set<String> get all => {for (final s in map.values) ...s};
  @override
  Set<String> of(String spaceId) => map[spaceId] ?? const {};
}

class _Directory extends Fake implements CoreDirectory {
  @override
  List<CorePlaceRoom> get all => const [
    CorePlaceRoom(id: '!p1', name: 'Garden talk', members: 214),
    CorePlaceRoom(
      id: '!p2',
      name: 'Night photographers',
      members: 58,
      topic: 'Long exposures and city lights',
      door: CoreDoor.ask,
    ),
  ];
  @override
  Future<bool> more() async => false;
  @override
  void close() {}
}

class _Confirm extends Fake implements CoreConfirm {
  final heard = StreamController<void>.broadcast();
  @override
  Stream<void> get changes => heard.stream;
  @override
  CoreConfirmStep step = CoreConfirmStep.none;
  @override
  String? get person => null;
  @override
  String? get device => null;
  @override
  bool get own => true;
  @override
  List<int> get numbers => const [];
  @override
  List<({String picture, String name})> get pictures => const [
    (picture: '🐶', name: 'Dog'),
    (picture: '🎂', name: 'Cake'),
    (picture: '⚓', name: 'Anchor'),
    (picture: '🔑', name: 'Key'),
    (picture: '🌵', name: 'Cactus'),
    (picture: '🎸', name: 'Guitar'),
    (picture: '🚲', name: 'Bicycle'),
  ];
  void to(CoreConfirmStep s) {
    step = s;
    heard.add(null);
  }

  @override
  Future<void> ask() async => to(CoreConfirmStep.waiting);
  @override
  Future<void> same() async => to(CoreConfirmStep.done);
  @override
  Future<void> stop() async => to(CoreConfirmStep.none);
}

class _Statuses extends Fake implements CoreStatuses {
  final heard = StreamController<void>.broadcast();
  final all = <String, CoreStatus>{};
  @override
  Stream<void> get changes => heard.stream;
  @override
  CoreStatus? of(String person) => all[person];
  @override
  CoreStatus? get mine => all['me'];
  @override
  void soon([Duration wait = Duration.zero]) {}
  @override
  Future<void> set({
    required String text,
    String emoji = '',
    DateTime? until,
  }) async {
    all['me'] = CoreStatus({
      'text': text,
      'emoji': emoji,
      'until': ?until?.millisecondsSinceEpoch,
    });
    heard.add(null);
  }
}

class _Tags extends Fake implements CoreTags {
  final heard = StreamController<void>.broadcast();
  final all = <String, CoreTag>{};
  @override
  Stream<void> get changes => heard.stream;
  @override
  CoreTag? of(String person) => all[person];
  @override
  CoreTag? get mine => all['me'];
  @override
  List<CoreChat> get groups => const [
    CoreChat(id: '!g1', name: 'Wave Lovers', members: 9),
    CoreChat(id: '!g2', name: 'Book club', members: 4),
  ];
  @override
  Future<void> pick(CoreChat? group) async {
    group == null
        ? all.remove('me')
        : all['me'] = CoreTag(CoreTag.of(group.name), group: group.id);
    heard.add(null);
  }
}

final channels = <String>[];

class _Account extends Fake implements CoreAccount {
  @override
  Future<String> newChannel(
    String spaceId,
    String name, {
    List<String> people = const [],
    bool voice = false,
  }) async {
    channels.add('$name $voice');
    return '!new';
  }

  int taken = 640 << 20;
  (int, int)? limits;
  @override
  Future<({int media, int rest})> stored() async =>
      (media: taken, rest: 48 << 20);
  @override
  Future<void> keepMedia({
    required int megabytes,
    required int days,
    bool now = false,
  }) async => limits = (megabytes, days);
  @override
  Future<void> emptyMedia() async => taken = 0;
  @override
  late final CoreOnline online = CoreOnline(
    (person) async => there[person],
    () => true,
  );
  final there = <String, CorePresence>{
    '@meera:unredacted.org': const CorePresence(online: true),
  };
  @override
  bool strictly = true;
  @override
  Future<List<CoreThread>> threads(String chatId) async => [
    CoreThread(
      id: '\$t',
      sender: '@sam:unredacted.org',
      name: 'Sam',
      words: _text('Who brings the snacks?'),
      replies: 3,
      time: DateTime(2026, 12, 27, 18),
    ),
  ];
  @override
  final _Tags tags = _Tags();
  @override
  final _Statuses statuses = _Statuses();
  CorePerson mine = const CorePerson(id: '@ash:x.org', name: 'Ash');
  final store = <String, Map<String, Object?>>{};
  @override
  Future<Map<String, Object?>?> kept(String type) async => store[type];
  @override
  Future<void> keep(String type, Map<String, Object?> what) async =>
      store[type] = what;
  @override
  Future<CorePerson> me() async => mine;
  @override
  Future<void> rename(String name) async {
    done.add('rename $name');
    mine = CorePerson(id: mine.id, name: name);
  }
  final done = <String>[];
  @override
  final _Confirm confirm = _Confirm();
  List<CoreSignIn> places = [
    const CoreSignIn(id: 'ME', name: 'Keepr on vivo X300', here: true),
    CoreSignIn(
      id: 'PAD',
      name: 'MatePad',
      seen: DateTime(2026, 12, 26, 20),
      confirmed: true,
    ),
    CoreSignIn(id: 'WEB', name: 'Firefox', seen: DateTime(2026, 11, 2)),
  ];
  @override
  Future<List<CoreSignIn>> signIns() async => places;
  @override
  Future<void> endSignIns(List<String> devices, {String? password}) async {
    if (password == null) {
      throw const CoreProblem(CoreTrouble.needsPassword, '');
    }
    if (password != 'right') {
      throw const CoreProblem(CoreTrouble.wrongPassword, '');
    }
    done.add('end ${devices.join(' ')}');
    places = [...places.where((d) => !devices.contains(d.id))];
  }

  @override
  Future<void> changePassword({
    required String now,
    required String next,
    required bool signOutOthers,
  }) async => now == 'right'
      ? done.add('password $next $signOutOthers')
      : throw const CoreProblem(CoreTrouble.wrongPassword, '');
  @override
  final _Keys keys;
  @override
  final _Chats chats;
  @override
  final _Chats spaces;
  @override
  final _Inside inside;
  _Account(this.chats, this.spaces, this.inside, {bool open = true})
    : keys = _Keys(open);
  @override
  String get id => '@me:unredacted.org';
  @override
  CoreSync get sync => CoreSync.online;
  @override
  Stream<CoreSync> get syncs => const Stream.empty();
  @override
  Future<Uint8List> picture(String url, int size) async => throw 'none';
  @override
  Stream<bool> typing(String chatId) =>
      chatId == '!b' ? Stream.value(true) : const Stream.empty();
  @override
  Future<void> say(String chatId, String text) async =>
      done.add('say $chatId $text');
  final barred = {'@loud:x.org'};
  @override
  Future<Set<String>> blocked() async => {...barred};
  @override
  Future<void> block(String person, bool on) async =>
      on ? barred.add(person) : barred.remove(person);
  @override
  Future<CorePerson> person(String id) async =>
      CorePerson(id: id, name: id == '@loud:x.org' ? 'Loud one' : null);
  @override
  bool openly = true;
  var told = [
    const CoreRule(kind: 'override', id: '.m.rule.master', on: false),
    const CoreRule(kind: 'override', id: '!b', on: true, quiet: true),
    const CoreRule(
      kind: 'override',
      id: '.m.rule.is_user_mention',
      on: true,
    ),
    const CoreRule(kind: 'underride', id: '.m.rule.call', on: true),
    const CoreRule(
      kind: 'underride',
      id: '.m.rule.room_one_to_one',
      on: true,
    ),
    const CoreRule(kind: 'underride', id: '.m.rule.message', on: true),
  ];
  @override
  Future<List<CoreRule>> rules() async => told;
  @override
  Future<void> setRules(Iterable<CoreRule> some, bool on) async {
    final ids = {for (final r in some) r.id};
    told = [
      for (final r in told)
        ids.contains(r.id)
            ? CoreRule(kind: r.kind, id: r.id, on: on, quiet: r.quiet)
            : r,
    ];
  }

  @override
  Future<void> dropRule(CoreRule r) async =>
      told = [...told.where((l) => l.id != r.id)];
  var mails = [const CoreAddress('me@example.org')];
  bool opened = false;
  @override
  Future<List<CoreAddress>> addresses() async => mails;
  @override
  Future<String> writeEmail(String email, String secret) async {
    done.add('write $email');
    return 'sid';
  }

  @override
  Future<void> addEmail(String sid, String secret, {String? password}) async {
    if (password == null) {
      throw const CoreProblem(CoreTrouble.needsPassword, '');
    }
    mails = [...mails, const CoreAddress('new@example.org')];
  }

  @override
  Future<void> end({String? password}) async {
    if (password == null) {
      throw const CoreProblem(CoreTrouble.needsPassword, '');
    }
    done.add('end account');
  }
  @override
  Future<void> pin(String chatId, bool on) async => done.add('pin $chatId $on');
  @override
  Future<void> leave(String chatId) async => done.add('leave $chatId');
  @override
  Future<CoreDirectory> directory({String? server, String words = ''}) async =>
      _Directory();
  @override
  Future<List<CorePlaceRoom>> lookInside(String spaceId) async => const [
    CorePlaceRoom(id: '!news', name: 'announcements', members: 12, joined: true),
    CorePlaceRoom(id: '!help', name: 'help', members: 9),
    CorePlaceRoom(id: '!vip', name: 'team', members: 4, door: CoreDoor.ask),
    CorePlaceRoom(id: '!talk', name: 'evening talk', joined: true, voice: true),
  ];
  @override
  Future<List<CorePerson>> members(String chatId) async => const [
    CorePerson(id: '@me:unredacted.org', name: 'Me'),
    CorePerson(id: '@sam:unredacted.org', name: 'Sam'),
  ];
}

CoreWords _text(String t) => (kind: CoreKind.text, text: t);

List<CoreChat> _some() {
  final now = DateTime.now();
  return [
    CoreChat(id: '!inv', name: 'Leela', invited: true, direct: true),
    CoreChat(
      id: '!a',
      name: 'Meera',
      direct: true,
      unread: 2,
      last: _text('Are you free this evening?'),
      time: now.subtract(const Duration(minutes: 4)),
      person: '@meera:unredacted.org',
    ),
    CoreChat(
      id: '!b',
      name: 'Weekend plans',
      unread: 14,
      members: 6,
      last: (kind: CoreKind.photo, text: ''),
      time: now.subtract(const Duration(hours: 1)),
    ),
    CoreChat(id: '!pin', name: 'Dad', direct: true, pinned: true, time: now),
    CoreChat(
      id: '!news',
      name: 'announcements',
      members: 12,
      last: _text('In a space'),
      time: now,
    ),
    CoreChat(id: '!old', name: 'Old one', direct: true, archived: true),
    for (var i = 0; i < 14; i++)
      CoreChat(
        id: '!r$i',
        name: ['Arjun', 'Book club', 'Nina', 'Football'][i % 4] + ' $i',
        direct: i.isEven,
        members: 5,
        muted: i == 1,
        last: i == 2
            ? (kind: CoreKind.locked, text: '')
            : _text('A message from earlier today'),
        lastIsMine: i == 0,
        time: now.subtract(Duration(days: i)),
      ),
  ];
}

void main() {
  final shots = Platform.environment['KEEPR_SHOTS'];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    // the rows don't wait for the opening
    await AppSettings.vibeBootIntro.setItem(false);
    // real letters and icons in the pictures
    for (final (family, files) in [
      (
        'LexendDeca',
        [
          for (final f in Directory('assets/fonts').listSync())
            if (f.path.contains('LexendDeca')) f.path,
        ],
      ),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(
          File(f).readAsBytes().then((b) => ByteData.sublistView(b)),
        );
      }
      await loader.load();
    }
    final icons = Platform.environment['KEEPR_ICONS'];
    await (FontLoader('KeeprIcons')..addFont(
          File(
            'assets/fonts/KeeprIcons.ttf',
          ).readAsBytes().then((b) => ByteData.sublistView(b)),
        ))
        .load();
    if (icons != null) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(File(icons).readAsBytes().then((b) => ByteData.sublistView(b)));
      await loader.load();
    }
  });

  Future<_Account> home(
    WidgetTester tester, {
    List<CoreChat>? chats,
    bool open = true,
    ColorScheme? colours,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final account = _Account(
      _Chats(chats ?? _some()),
      _Chats([
        if (chats == null)
          const CoreChat(id: '!club', name: 'Photo club', members: 12),
      ]),
      _Inside({
        '!club': {'!news', '!help'},
      }),
      open: open,
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('all'),
        child: ThemeBuilder(
          builder: (_, _, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: ThemeData(
            extensions: [VibeLight.picked],
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: VibePageTransitionsBuilder(),
                TargetPlatform.linux: VibePageTransitionsBuilder(),
              },
            ),
            fontFamily: 'LexendDeca',
            colorScheme: colours ?? VibeLight.picked.tint(ColorScheme.fromSeed(
              seedColor: const Color(0xFF7A5CC0),
              brightness: Brightness.dark,
            )),
          ),
          home: VibeCoreHome(
            account: account,
            numbers: const SizedBox(height: 10),
            onSignOut: () {},
          ),
        ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    return account;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('all')),
      );
      final image = await box.toImage(pixelRatio: 1.2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// The dots open your profile, the settings are on it.
  Future<void> toSetting(WidgetTester tester, String page) async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await settle(tester);
    await tester.tap(find.byTooltip('More').first);
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Settings'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Settings'));
    await settle(tester);
    await tester.tap(find.text('Settings'));
    await settle(tester);
    if (page == 'Devices') await shot(tester, 'a0-settings');
    await tester.ensureVisible(find.text(page).last);
    await settle(tester);
    await tester.tap(find.text(page).last);
  }

  testWidgets('shows the right chats, filters and searches', (tester) async {
    await home(tester);
    await settle(tester);
    await shot(tester, '1-home');
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Online',
      ), findsOneWidget);
    expect(find.text('Wants to chat with you'), findsOneWidget);
    expect(find.byType(CoreFreshCard), findsNWidgets(2));
    // archived ones, and chats of a space, aren't in the list
    expect(find.text('Old one'), findsNothing);
    expect(find.text('announcements'), findsNothing);

    await tester.drag(find.byType(CoreChatRow).first, const Offset(0, -500));
    await settle(tester);
    await shot(tester, '2-scrolled');
    await tester.tap(find.text('Unread'));
    await settle(tester);
    expect(find.byType(CoreFreshCard), findsNWidgets(2));
    expect(find.byType(CoreChatRow), findsNothing);
    await tester.tap(find.text('Groups'));
    await settle(tester);
    expect(find.text('Meera'), findsNothing);
    expect(find.text('Weekend plans'), findsOneWidget);
    await tester.drag(find.text('Direct'), const Offset(300, 0));
    await settle(tester);
    await tester.tap(find.text('All'));
    await settle(tester);

    await tester.tap(find.byTooltip('Search'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'football');
    await settle(tester);
    expect(find.byType(CoreChatRow), findsNWidgets(3));
    expect(find.byType(CoreFreshCard), findsNothing);
  });

  testWidgets("who's online is asked for whoever is on the screen", (
    tester,
  ) async {
    final asked = <String>[];
    var connected = true;
    final online = CoreOnline((p) async {
      asked.add(p);
      return const CorePresence(online: true);
    }, () => connected);
    online
      ..show('a')
      ..show('a')
      ..show('b');
    await tester.pump(const Duration(milliseconds: 10));
    // once each, however many rows show them
    expect(asked, ['a', 'b']);
    expect(online.of('a')!.online, isTrue);
    connected = false;
    expect(online.of('a')!.online, isFalse);
    online
      ..leave('a')
      ..leave('a')
      ..leave('b')
      ..close();
  });

  testWidgets('a quick reply survives a reordered list', (tester) async {
    final account = await home(tester);
    final box = find.descendant(
      of: find.widgetWithText(CoreFreshCard, 'Weekend plans'),
      matching: find.byType(TextField),
    );
    await tester.enterText(box, 'On my way');
    final all = account.chats.all;
    account.chats.all = [all[0], all[2], all[1], ...all.skip(3)];
    account.chats.heard.add(null);
    await settle(tester);
    expect(find.text('On my way'), findsOneWidget);
    await tester.tap(find.text('Send'));
    await settle(tester);
    expect(account.done, ['say !b On my way']);
    expect(find.text('On my way'), findsNothing);
  });

  testWidgets('holding a chat: pin it', (tester) async {
    final account = await home(tester);
    await tester.longPress(find.text('Arjun 0'));
    await settle(tester);
    await shot(tester, '3-hold');
    expect(find.text('Archive'), findsOneWidget);
    await tester.tap(find.text('Pin'));
    await settle(tester);
    expect(account.done, ['pin !r0 true']);
    expect(find.text('Archive'), findsNothing);
  });

  testWidgets('spaces and what is in them', (tester) async {
    await home(tester);
    await tester.drag(find.text('Groups'), const Offset(-200, 0));
    await settle(tester);
    await tester.tap(find.text('Spaces'));
    await settle(tester);
    await tester.tap(find.text('Photo club'));
    await settle(tester);
    expect(find.byType(CoreSpacePage), findsOneWidget);
    expect(find.text('announcements'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    expect(find.text('Ask'), findsOneWidget);
    expect(find.text('VOICE'), findsOneWidget);
    expect(find.text('evening talk'), findsOneWidget);
    await shot(tester, '4-space');
    // a new one, for talking
    await tester.tap(find.byIcon(KeeprIcons.add).first);
    await settle(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Voice'));
    await settle(tester);
    await shot(tester, '4-voice');
    await tester.enterText(find.byType(TextField).last, 'late night');
    await tester.tap(find.text('Create'));
    await settle(tester);
    expect(channels, ['late night true']);
    await tester.tap(find.text('Threads'));
    await settle(tester);
    expect(find.text('Who brings the snacks?'), findsOneWidget);
    await shot(tester, '4-threads');
    await tester.tap(find.text('People'));
    await settle(tester);
    expect(find.text('Sam'), findsOneWidget);
  });

  testWidgets('starting something', (tester) async {
    await home(tester);
    await tester.tap(find.byTooltip('New chat'));
    await settle(tester);
    expect(find.byType(CoreStartPage), findsOneWidget);
    expect(find.text('Garden talk'), findsOneWidget);
    await shot(tester, '5-start');
    await tester.tap(find.text('Start a chat'));
    await settle(tester);
    expect(find.text('Find someone'), findsOneWidget);
    await shot(tester, '6-find');
  });

  testWidgets('a new group, public with an address', (tester) async {
    await home(tester);
    CoreCreatePage.open(
      tester.element(find.byType(VibeCoreHome)),
      tester.widget<VibeCoreHome>(find.byType(VibeCoreHome)).account,
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Book Club!');
    await tester.tap(find.text('Public'));
    await settle(tester);
    expect(find.text('book-club'), findsOneWidget);
    expect(find.text('Meera'), findsOneWidget);
    await shot(tester, '7-create');
  });

  testWidgets('devices: confirm this one, sign another out', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await toSetting(tester, 'Devices');
    await settle(tester);
    await shot(tester, 'a-devices');
    expect(find.text('Not confirmed'), findsNWidgets(2));

    await tester.tap(find.text('Keepr on vivo X300'));
    await settle(tester);
    // this device can't be signed out from here
    expect(find.text('Sign out'), findsNothing);
    await tester.tap(find.text('Confirm'));
    await settle(tester);
    expect(find.text('Waiting for your other device'), findsOneWidget);
    account.confirm.to(CoreConfirmStep.compare);
    await settle(tester);
    await shot(tester, 'b-confirm');
    expect(find.text('Cactus'), findsOneWidget);
    await tester.tap(find.text('They match'));
    await settle(tester);
    await tester.tap(find.text('Done'));
    await settle(tester);

    await tester.tap(find.text('MatePad'));
    await settle(tester);
    await tester.tap(find.text('Sign out'));
    await settle(tester);
    await tester.tap(find.text('Sign out').last);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Sign out').last);
    await settle(tester);
    expect(find.text("That isn't your password."), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'right');
    await tester.tap(find.text('Sign out').last);
    await settle(tester);
    expect(account.done, ['end PAD']);
    expect(find.text('MatePad'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('your name and status', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await tester.tap(find.byTooltip('More').first);
    await settle(tester);
    expect(find.text('Ash'), findsWidgets);
    expect(find.text('Save status'), findsNothing);
    await tester.tap(find.byIcon(KeeprIcons.edit));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Ashish');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(account.done, ['rename Ashish']);
    expect(find.text('Ashish'), findsWidgets);

    await tester.enterText(find.byType(TextField).last, 'On a walk');
    await settle(tester);
    await tester.ensureVisible(find.text('Save status'));
    await tester.tap(find.text('1 hour'));
    await settle(tester);
    await shot(tester, 'd-profile');
    await tester.tap(find.text('Save status'));
    await settle(tester);
    expect(account.statuses.mine!.text, 'On a walk');
    expect(account.statuses.mine!.until, isNotNull);
    await tester.ensureVisible(find.text('Clear status'));
    await tester.tap(find.text('Clear status'));
    await settle(tester);
    expect(account.statuses.mine!.active, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('name colours, a pill and a group tag', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await tester.tap(find.byTooltip('More').first);
    await settle(tester);
    await tester.tap(find.byIcon(KeeprIcons.edit));
    await settle(tester);
    // red, beside "no colour"
    await tester.tapAt(
      tester.getCenter(find.byIcon(KeeprIcons.block).last) +
          const Offset(44, 0),
    );
    await settle(tester);
    await shot(tester, 'e-name');
    await tester.tap(find.text('Save'));
    await settle(tester);
    var (plain, style) = VibeNameStyle.split(account.mine.name!);
    expect(plain, 'Ash');
    expect(style, VibeNameStyle.presets.first);

    await tester.ensureVisible(find.text('Show my name in a pill'));
    await settle(tester);
    await tester.tap(find.text('Show my name in a pill'));
    await settle(tester);
    (plain, style) = VibeNameStyle.split(account.mine.name!);
    expect(plain, 'Ash');
    expect(style, VibeNameStyle.presets.first.withPill(true));

    await tester.tap(find.text('Group tag'));
    await settle(tester);
    await shot(tester, 'f-tag');
    await tester.tap(find.text('Wave Lovers'));
    await settle(tester);
    expect(account.tags.mine!.tag, 'WAVE');
    expect(find.text('WAVE'), findsOneWidget);
    await shot(tester, 'g-options');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new password', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await toSetting(tester, 'Security & encryption');
    await settle(tester);
    await tester.ensureVisible(find.text('Change password'));
    await settle(tester);
    await tester.tap(find.text('Change password'));
    await settle(tester);
    Finder field(int i) => find.byType(TextField).at(
      find.byType(TextField).evaluate().length - 3 + i,
    );
    await tester.enterText(field(0), 'wrong');
    await tester.enterText(field(1), 'long enough');
    await tester.enterText(field(2), 'long enoug');
    await tester.tap(find.text('Change'));
    await settle(tester);
    expect(find.text("The two new ones aren't the same."), findsOneWidget);
    await tester.enterText(field(2), 'long enough');
    await tester.tap(find.text('Change'));
    await settle(tester);
    expect(find.text("That isn't your password."), findsOneWidget);
    await shot(tester, 'c-password');
    await tester.enterText(field(0), 'right');
    await tester.tap(find.text('Change'));
    await settle(tester);
    expect(account.done, ['password long enough true']);
    expect(find.text('Change'), findsNothing);
  });

  testWidgets('unlocking with the recovery key', (tester) async {
    await home(tester, open: false);
    await settle(tester);
    await tester.tap(find.text('Unlock your messages'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Unlock'));
    await settle(tester);
    expect(find.text("That isn't this account's recovery key."), findsOneWidget);
    await shot(tester, '9-unlock');
    await tester.enterText(find.byType(TextField).last, 'right');
    await tester.tap(find.text('Unlock'));
    await settle(tester);
    expect(find.text('Unlock your messages'), findsNothing);
  });

  /// The first page alone.
  Future<(_Doors, List<bool>)> first(WidgetTester tester) async {
    final account = await home(tester);
    final doors = _Doors(account);
    final came = <bool>[];
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('all'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          theme: ThemeData(
            extensions: [VibeLight.picked],
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: VibePageTransitionsBuilder(),
                TargetPlatform.linux: VibePageTransitionsBuilder(),
              },
            ),
            fontFamily: 'LexendDeca',
            colorScheme: VibeLight.picked.tint(ColorScheme.fromSeed(
              seedColor: const Color(0xFF7A5CC0),
              brightness: Brightness.dark,
            )),
          ),
          home: CoreFirstPage(
            key: UniqueKey(),
            doors: doors,
            onIn: (_, {required fresh}) => came.add(fresh),
          ),
        ),
      ),
    );
    await settle(tester);
    return (doors, came);
  }

  testWidgets('creating an account', (tester) async {
    final (doors, came) = await first(tester);
    await shot(tester, 'k-create');
    Future<void> go() async {
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Create account'),
      );
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await settle(tester);
    }

    await go();
    expect(find.text('Tick the box to accept the terms first'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await settle(tester);
    final boxes = find.byType(TextField);
    await tester.enterText(boxes.at(0), 'taken');
    await tester.enterText(boxes.at(1), 'a long pass');
    await tester.enterText(boxes.at(2), 'another one');
    await go();
    expect(find.text('Passwords do not match'), findsOneWidget);
    await tester.enterText(boxes.at(2), 'a long pass');
    await go();
    expect(find.text('That username is taken.'), findsOneWidget);
    await tester.enterText(boxes.at(0), '@Quin');
    await go();
    expect(find.text('Invite code'), findsOneWidget);
    await shot(tester, 'l-code');
    await tester.enterText(find.byType(TextField).last, 'abc');
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(doors.said, [
      'quin with abc at https://matrix.unredacted.org',
      'quin in at matrix.unredacted.org, new',
    ]);
    expect(came, [true]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signing in', (tester) async {
    final (doors, came) = await first(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(tester);
    await tester.tap(find.textContaining('Log in', findRichText: true).last);
    await settle(tester);
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '@ash:example.org');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    // ticked in the test before, and it stays ticked
    if (tester.widget<Checkbox>(find.byType(Checkbox)).value != true) {
      await tester.tap(find.byType(Checkbox));
    }
    await settle(tester);
    await shot(tester, 'm-login');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log in'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    expect(find.text('Wrong name or password.'), findsOneWidget);
    expect(came, isEmpty);
    await tester.enterText(find.byType(TextField).at(1), 'right');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log in'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    for (var i = 0; i < 11; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await shot(tester, 'n-signing-in');
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    expect(doors.said, ['@ash:example.org in at example.org']);
    expect(came, [false]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what notifies', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await toSetting(tester, 'Notifications');
    await settle(tester);
    await shot(tester, 'p-notify');
    bool on(String id) => account.told.singleWhere((r) => r.id == id).on;
    await tester.ensureVisible(find.text('Groups').last);
    await settle(tester);
    await tester.tap(find.text('Groups').last);
    await settle(tester);
    expect(on('.m.rule.message'), isFalse);
    expect(on('.m.rule.room_one_to_one'), isTrue);

    await tester.ensureVisible(find.text('Muted'));
    await settle(tester);
    await tester.tap(find.text('Muted'));
    await settle(tester);
    await tester.tap(find.text('Back to the usual setting'));
    await settle(tester);
    expect(account.told.where((r) => r.id == '!b'), isEmpty);
    await tester.ensureVisible(find.text('Hide what they say'));
    await settle(tester);
    await tester.tap(find.text('Hide what they say'));
    await settle(tester);
    expect(AppSettings.vibeHideNotificationContent.value, isTrue);
    await AppSettings.vibeHideNotificationContent.setItem(false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another app shares something: pick a chat', (tester) async {
    final account = await home(tester);
    await settle(tester);
    unawaited(CoreShareIn.take!([XFile('/tmp/trip.pdf')], 'Look at this'));
    await settle(tester);
    expect(find.text('Share to'), findsOneWidget);
    await shot(tester, 'p2-share');
    await tester.tap(find.text('Meera').last);
    await settle(tester);
    final chat = account.chats.all.singleWhere((c) => c.name == 'Meera');
    expect(
      AppSettings.store.getString(CoreTextBox.keyOf(chat.id, null)),
      contains('Look at this'),
    );
    expect(
      VibePendingFiles.waitingFor(
        CoreTextBox.filesOf(account.id, chat.id, null),
      ).single.path,
      '/tmp/trip.pdf',
    );
    VibePendingFiles.waitingFor(
      CoreTextBox.filesOf(account.id, chat.id, null),
    ).clear();
    tester.takeException();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('security: blocked people, emails, closing', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await toSetting(tester, 'Security & encryption');
    await settle(tester);
    await shot(tester, 'q-security');
    Future<void> go(String row) async {
      await tester.ensureVisible(find.text(row));
      await settle(tester);
      await tester.tap(find.text(row));
      await settle(tester);
    }

    await go("Show when I've read");
    expect(account.openly, isFalse);
    await AppSettings.sendPublicReadReceipts.setItem(true);

    await go('Status and local time');
    await shot(tester, 'r-audience');
    await tester.tap(find.text('People I pick'));
    await settle(tester);
    await tester.tap(find.text('Meera').last);
    await settle(tester);
    await shot(tester, 's-people');
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(AppSettings.vibeStatusAudience.value, 'picked');
    expect(AppSettings.vibeStatusAllowed.value, '@meera:unredacted.org');
    await AppSettings.vibeStatusAudience.setItem('everyone');

    await go('Blocked people');
    expect(find.text('Loud one'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'not a name');
    await tester.tap(find.byTooltip('Block'));
    await settle(tester);
    expect(find.text('Type an address like @name:server.org'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '@bad:y.org');
    await tester.tap(find.byTooltip('Block'));
    await settle(tester);
    await shot(tester, 't-blocked');
    expect(account.barred, {'@loud:x.org', '@bad:y.org'});
    await tester.tap(find.text('Unblock').last);
    await settle(tester);
    expect(account.barred, {'@bad:y.org'});
    await tester.pageBack();
    await settle(tester);

    await go('Email addresses');
    await tester.tap(find.text('Add an email'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'new@example.org');
    await tester.tap(find.text('Send a link'));
    await settle(tester);
    await tester.tap(find.text("I've opened it"));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'right');
    await tester.tap(find.text('Add email'));
    await settle(tester);
    expect(find.text('new@example.org'), findsOneWidget);
    await shot(tester, 'u-emails');
    await tester.pageBack();
    await settle(tester);

    await go('Close account');
    // not before the name is typed out
    await tester.tap(find.text('Close account').last);
    await settle(tester);
    expect(find.text('Close your account?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), account.id);
    await settle(tester);
    await shot(tester, 'v-close');
    await tester.tap(find.text('Close account').last);
    await settle(tester);
    expect(account.done, isNot(contains('end account')));
    await tester.enterText(find.byType(TextField), 'right');
    await tester.tap(find.text('Close account').last);
    await settle(tester);
    expect(account.done, contains('end account'));
    expect(find.text('Security'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a key file', (tester) async {
    await home(tester);
    await settle(tester);
    await toSetting(tester, 'Security & encryption');
    await settle(tester);
    await tester.ensureVisible(find.text('Key file'));
    await settle(tester);
    await tester.tap(find.text('Key file'));
    await settle(tester);
    Finder box(String hint) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == hint,
    );
    await tester.enterText(box('A password for the file'), 'long enough');
    await tester.enterText(box('Once more'), 'not the same');
    await tester.tap(find.text('Save a key file'));
    await settle(tester);
    await shot(tester, 'o-key-file');
    expect(find.text("The two passwords aren't the same."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new recovery key', (tester) async {
    final account = await home(tester);
    await settle(tester);
    await toSetting(tester, 'Security & encryption');
    await settle(tester);
    await tester.ensureVisible(find.text('Recovery key'));
    await settle(tester);
    await tester.tap(find.text('Recovery key'));
    await settle(tester);
    await shot(tester, 'h-recovery');
    await tester.tap(find.text('Make a new key'));
    await settle(tester);
    expect(account.keys.done, ['change']);
    await shot(tester, 'i-key');
    // not away before it's saved
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.text('Save your recovery key'), findsOneWidget);
    await tester.tap(find.text("I've saved it somewhere safe"));
    await settle(tester);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await settle(tester);
    expect(find.text('Save your recovery key'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customisation, the wallpaper and chat settings', (tester) async {
    final account = await home(tester);
    Future<void> open(String what) async {
      await settle(tester);
      await toSetting(tester, what);
      await settle(tester);
    }

    await open('Look');
    await shot(tester, 'y1-style');
    await tester.ensureVisible(find.text('Chat wallpaper'));
    await settle(tester);
    await shot(tester, 'y2-style');
    await tester.tap(find.text('Chat wallpaper'));
    await settle(tester);
    await shot(tester, 'y3-wall');
    expect(find.text('Your photo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await settle(tester);
    await tester.pageBack();
    await open('Chats');
    await shot(tester, 'y4-chats');
    await tester.tap(find.text('Hide deleted messages'));
    await settle(tester);
    expect(AppSettings.hideRedactedEvents.value, isTrue);
    await AppSettings.hideRedactedEvents.setItem(false);
    expect(account.store, isEmpty);
    expect(tester.takeException(), isNull);
    // whatever was still fading or saving
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  for (final b in Brightness.values) {
    testWidgets('classic, ${b.name}: one plain list, tabs, Look', (
      tester,
    ) async {
      await classicLook(true);
      addTearDown(() => classicLook(false));
      await home(tester, colours: classicColours(b));
      await settle(tester);
      await shot(tester, 'k1-home-${b.name}');
      // new ones are rows like the others
      expect(find.byType(CoreFreshCard), findsNothing);
      await tester.tap(find.textContaining('Unread'));
      await settle(tester);
      expect(find.byType(CoreChatRow), findsNWidgets(2));
      await tester.tap(find.text('All'));
      await settle(tester);
      await toSetting(tester, 'Devices');
      await settle(tester);
      await toSetting(tester, 'Look');
      await settle(tester);
      await shot(tester, 'k2-look-${b.name}');
      expect(find.text('Your colour'), findsOneWidget);
      await tester.ensureVisible(find.text('Message effects'));
      await settle(tester);
      await shot(tester, 'k3-look-${b.name}');
      await tester.tap(find.text('Message effects'));
      await settle(tester);
      expect(AppSettings.vibeEffects.value, isTrue);
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .popUntil((r) => r.isFirst);
      await settle(tester);
      await tester.tap(find.byTooltip('More').first);
      await settle(tester);
      await shot(tester, 'k4-me-${b.name}');
      await tester.ensureVisible(find.text('Settings'));
      await settle(tester);
      await tester.tap(find.text('Settings'));
      await settle(tester);
      await shot(tester, 'k5-settings-${b.name}');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('backups: today\'s page, only by hand', (tester) async {
    await home(tester);
    await settle(tester);
    await toSetting(tester, 'Backups');
    await settle(tester);
    expect(find.text('Back up now'), findsOneWidget);
    expect(find.text('Open a backup'), findsOneWidget);
    expect(find.text('Back up automatically'), findsNothing);
    await shot(tester, 'z2-backups');
    expect(tester.takeException(), isNull);
  });

  testWidgets('storage: limits, and emptying it', (tester) async {
    final account = await home(tester);
    addTearDown(() async {
      await AppSettings.vibeCacheLimitMb.setItem(0);
    });
    await settle(tester);
    await toSetting(tester, 'Storage');
    await settle(tester);
    expect(find.text('640 MB'), findsOneWidget);
    await shot(tester, 'z1-storage');
    await tester.tap(find.text('Size limit'));
    await settle(tester);
    await tester.tap(find.text('5 GB'));
    await settle(tester);
    expect(account.limits, (5 * 1024, 0));
    expect(find.text('5 GB'), findsOneWidget);
    await tester.tap(find.text('Clear photos, videos and files'));
    await settle(tester);
    expect(find.text('640 MB'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stickers: name one, hide a pack, delete one', (tester) async {
    final account = await home(tester);
    Map<String, Object?> one(String from) => {
      'url': 'mxc://x.org/$from',
      'usage': ['sticker'],
      'chat.keepr.pack': from,
      'theirs': 1,
    };
    account.store[CorePack.mineType] = {
      'images': {
        'cat_1': one('Cats'),
        'cat_2': one('Cats'),
        'tea': one('Drinks'),
      },
    };
    await settle(tester);
    await toSetting(tester, 'Stickers and emoji');
    await settle(tester);
    await shot(tester, 'k1-packs');
    expect(find.text('cat_1'), findsOneWidget);
    expect(find.text('Cats'), findsOneWidget);

    await tester.ensureVisible(find.text('tea'));
    await settle(tester);
    await tester.tap(find.text('tea'));
    await settle(tester);
    await shot(tester, 'k2-one');
    await tester.enterText(find.byType(TextField).last, 'cat_1');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Another one has this name'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'green tea');
    await tester.tap(find.text('Emoji').last);
    await tester.tap(find.text('Save'));
    await settle(tester);
    CorePack now() => CorePack(account.store[CorePack.mineType]!);
    expect(now().all.map((p) => p.code), ['cat_1', 'cat_2', 'green-tea']);
    expect(now().all.last.uses, {'sticker', 'emoticon'});

    await tester.tap(find.text('cat_2'));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(now().all.map((p) => p.code), ['cat_1', 'green-tea']);
    expect(CoreTray.mine(now()).map((p) => p.name), ['Cats', 'Drinks']);
    await CoreTray.setShown('Cats', false);
    expect(CoreTray.mine(now()).map((p) => p.name), ['Drinks']);
    await CoreTray.setShown('Cats', true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starting over without the key', (tester) async {
    final account = await home(tester, open: false);
    await settle(tester);
    await tester.tap(find.text('Unlock your messages'));
    await settle(tester);
    await tester.tap(find.text('I lost my key: start over'));
    await settle(tester);
    await tester.tap(find.text('Start over'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Start over'));
    await settle(tester);
    expect(find.text("That isn't your password."), findsOneWidget);
    await shot(tester, 'j-over');
    await tester.enterText(find.byType(TextField).last, 'right');
    await tester.tap(find.text('Start over'));
    await settle(tester);
    expect(account.keys.done, ['over']);
    expect(find.text('Save your recovery key'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nobody yet', (tester) async {
    await home(tester, chats: []);
    expect(find.text('No chats yet'), findsOneWidget);
    expect(find.text('Unread'), findsNothing);
    await shot(tester, '8-empty');
  });
}
