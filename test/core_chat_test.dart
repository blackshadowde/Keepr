// SPDX-License-Identifier: AGPL-3.0-or-later

// A chat on the new engine, with made-up messages. With KEEPR_SHOTS set to a
// folder it also saves pictures of the screens there.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'classic_look.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_emoji_files.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:vibe/vibe/vibe_pending_files.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_swipe.dart' show VibePageTransitionsBuilder;
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/core/core_online.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_confirm.dart';
import 'package:vibe/core/core_inside.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/core/core_laws.dart';
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_news.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_status.dart';
import 'package:vibe/core/core_tags.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/chat/core_chat.dart';
import 'package:vibe/vibe/chat/core_dock.dart';
import 'package:vibe/vibe/chat/core_chat_top.dart';
import 'package:vibe/vibe/chat/core_media.dart' show CoreStill;
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/chat/core_side.dart';
import 'package:vibe/vibe/chat/core_text_box.dart' show CoreTextBox;
import 'package:vibe/vibe/chat/core_viewer.dart';
import 'package:vibe/vibe/chat/core_write.dart';
import 'package:vibe/vibe/home/core_me.dart';
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_home_rows.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_style.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_date_pill.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:vibe/vibe/vibe_text_sticker.dart';
import 'package:vibe/vibe/vibe_typing_style.dart';

class _Source extends Fake implements rust.MediaSource {
  final String name;
  _Source(this.name);
  @override
  String url() => 'mxc://x/$name';
}

class _Messages extends Fake implements CoreMessages {
  final heard = StreamController<void>.broadcast();
  final done = <String>[];
  @override
  List<CoreMessage> all;
  @override
  String? unreadFrom;
  _Messages(this.all);
  @override
  Stream<void> get changes => heard.stream;
  @override
  Future<bool> older([int count = 30]) async => true;
  @override
  Future<bool> newer([int count = 30]) async => true;
  @override
  Future<void> read({bool openly = true}) async => done.add('read');
  @override
  Future<void> send(
    String text, {
    CoreWriting how = const CoreWriting(),
    CoreMessage? to,
  }) async => done.add(
    '${to == null ? 'send' : 'reply ${to.id}'} $text'
    '${how.people.isEmpty ? '' : ' to ${how.people.join()}'}',
  );
  final files = <(CoreOutgoing, CoreWriting)>[];
  @override
  Future<void> sendFile(
    CoreOutgoing f, {
    String? caption,
    CoreWriting how = const CoreWriting(),
    CoreMessage? to,
  }) async => files.add((f, how));
  @override
  Future<void> react(CoreMessage m, String key) async =>
      done.add('react ${m.id} $key');
  @override
  Future<void> vote(CoreMessage poll, List<String> answers) async =>
      done.add('vote ${answers.join()}');
  CoreOpener? open;
  @override
  set opener(CoreOpener? o) => open = o;
  @override
  void refresh() => heard.add(null);
  @override
  Future<void> edit(
    CoreMessage m,
    String text, {
    CoreWriting how = const CoreWriting(),
  }) async => done.add('edit ${m.id} $text');
  @override
  Future<void> pin(CoreMessage m, bool on) async => done.add('pin ${m.id} $on');
  @override
  Future<void> delete(CoreMessage m) async => done.add('delete ${m.id}');
  @override
  Future<void> viewed(CoreMessage m) async => done.add('viewed ${m.id}');
  @override
  void fetchReply(CoreMessage m) => done.add('fetch ${m.id}');
  @override
  void close() => done.add('close');
  void add(CoreMessage m) {
    all = [...all, m];
    heard.add(null);
  }
}

class _Room extends Fake implements CoreRoom {
  @override
  String get id => '!c';
  final heard = StreamController<void>.broadcast();
  @override
  List<String> typing = const [];
  @override
  List<String> pinned = const [];
  @override
  bool encrypted = true;
  @override
  bool mayWrite = true;
  @override
  bool get mayPin => true;
  @override
  bool mayDelete({required bool mine}) => mine;
  @override
  Stream<void> get changes => heard.stream;
  @override
  CorePerson person(String id) => CorePerson(
    id: id,
    name: _names[id],
    role: id == _leo ? CoreRole.admin : CoreRole.member,
  );
  @override
  Future<void> writing(bool on) async => wrote.add(on);
  final wrote = <bool>[];
  @override
  Future<List<CoreThread>> threads() async => const [];
  final set = <String, List<CoreState>>{};
  @override
  List<CoreState> states(String type) => set[type] ?? const [];
  @override
  bool maySet(String type) => true;
  @override
  void close() {}
}

const _me = '@me:x.org', _leo = '@leo:x.org', _mia = '@mia:x.org';
const _names = {_me: 'Me', _leo: 'Leo', _mia: 'Mia'};

class _Chats extends Fake implements CoreChats {
  @override
  final List<CoreChat> all;
  _Chats(this.all);
  @override
  Stream<void> get changes => const Stream.empty();
}

class _Inside extends Fake implements CoreInside {
  @override
  Set<String> get all => const {};
  @override
  Stream<void> get changes => const Stream.empty();
}

class _Keys extends Fake implements CoreKeys {
  @override
  bool get locked => false;
  @override
  CoreRecovery get recovery => CoreRecovery.ready;
  @override
  Stream<void> get changes => const Stream.empty();
}

class _Statuses extends Fake implements CoreStatuses {
  @override
  bool Function(String person) mayShow = (_) => true;
  final heard = StreamController<void>.broadcast();
  final all = <String, CoreStatus>{};
  @override
  Stream<void> get changes => heard.stream;
  @override
  CoreStatus? of(String person) => all[person];
  @override
  CoreStatus? get mine => all['me'];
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

class _Confirm extends Fake implements CoreConfirm {
  final heard = StreamController<void>.broadcast();
  @override
  Stream<void> get changes => heard.stream;
  @override
  CoreConfirmStep step = CoreConfirmStep.none;
  @override
  String? person;
  @override
  String? get device => null;
  @override
  bool get own => false;
  @override
  List<({String picture, String name})> get pictures => const [];
  @override
  Future<void> askPerson(String id) async {
    person = id;
    step = CoreConfirmStep.waiting;
    heard.add(null);
  }

  @override
  Future<void> stop() async {}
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
}

class _Account extends Fake implements CoreAccount {
  @override
  Stream<CoreNotice> get notices => const Stream.empty();
  @override
  late final CoreOnline online = CoreOnline(
    (person) async => there[person],
    () => true,
  );
  final there = <String, CorePresence>{};
  @override
  final _Tags tags = _Tags()..all[_leo] = const CoreTag('WAVE');
  @override
  Future<Set<String>> blocked() async => {...bad};
  final bad = <String>{};

  /// Yours is the highest, as the one who made the group.
  Map<String, Object?> rights = {
    'users': {_me: 100, _leo: 50},
  };
  final acts = <String>[];
  @override
  Future<CoreLaws> laws(String chatId) async => CoreLaws.read(
    laws: [(key: '', sender: _me, content: rights)],
    made: const [],
    me: _me,
  );
  @override
  Future<List<CorePerson>> invited(String chatId) async => const [
    CorePerson(id: '@zoe:x.org', name: 'Zoe'),
  ];
  @override
  Future<List<CorePerson>> banned(String chatId) async => [
    for (final a in acts)
      if (a.startsWith('ban ')) CorePerson(id: a.substring(4)),
  ];
  @override
  Future<void> removePerson(
    String chatId,
    String person, {
    bool ban = false,
  }) async => acts.add('${ban ? 'ban' : 'out'} $person');
  @override
  Future<void> invite(String chatId, String person) async =>
      acts.add('invite $person');
  @override
  Future<void> closeUp(String chatId) async => acts.add('private');
  @override
  Future<void> openUp(String chatId, String name) async =>
      acts.add('public $name');
  @override
  Future<void> setState(
    String chatId,
    String type,
    Map<String, Object?> content, {
    String key = '',
  }) async {
    if (type == CoreLaws.type) rights = content;
    if (type == VibeTypingStyle.type) {
      room.set[type] = [
        ...?room.set[type]?.where((s) => s.key != key),
        (key: key, sender: _me, content: content),
      ];
    }
  }

  @override
  Future<List<CoreState>> states(String chatId, String type) async =>
      room.states(type);

  @override
  String? address(String chatId) => null;
  @override
  Future<CorePerson> me() async => const CorePerson(id: _me, name: 'Ash');
  @override
  Future<CorePerson> person(String id) async => CorePerson(id: id, name: 'Ash');
  @override
  final _Confirm confirm = _Confirm();
  List<CorePerson> odd = const [];
  @override
  Future<List<CorePerson>> strangers(String chatId) async => odd;
  CoreTrust sure = const CoreTrust(confirmed: false);
  @override
  Future<CoreTrust> trust(String person) async => sure;
  @override
  Future<void> block(String person, bool on) async =>
      on ? bad.add(person) : bad.remove(person);
  @override
  Future<int> groupsWith(String person) async => 2;
  @override
  final _Statuses statuses = _Statuses();
  @override
  final CoreKeys keys = _Keys();
  @override
  final CoreInside inside = _Inside();
  @override
  final CoreChats spaces = _Chats(const []);
  @override
  final CoreChats chats = _Chats([
    for (final (i, n) in const [
      'Sunday walk',
      'Meera',
      'Book club',
      'Arjun',
      'House plans',
      'Nina',
      'Football',
      'Sana',
      'Photo club',
      'Ravi',
      'Tara',
    ].indexed)
      CoreChat(
        id: i == 0 ? '!c' : '!t$i',
        name: n,
        members: 3,
        direct: n.length < 6,
        unread: i == 1 ? 2 : 0,
        last: (kind: CoreKind.text, text: 'See you there'),
        time: DateTime.now().subtract(Duration(hours: i)),
      ),
  ]);
  @override
  Stream<bool> typing(String chatId) => const Stream.empty();
  final _Messages chat;
  final _Messages old;
  final _Messages pins;
  final Uint8List photo;
  final _Room room = _Room();
  final opened = <String>[];
  final said = StreamController<CoreNews>.broadcast();
  @override
  Stream<CoreNews> get news => said.stream;
  _Account(this.chat, this.photo, {List<CoreMessage> old = const []})
    : old = _Messages(old),
      pins = _Messages(const []);
  @override
  String get id => _me;
  @override
  CoreSync get sync => CoreSync.online;
  @override
  Stream<CoreSync> get syncs => const Stream.empty();
  @override
  Future<Uint8List> picture(String url, int size) async =>
      url == 'mxc://x/leo' ? photo : throw 'none';
  @override
  Future<List<CorePerson>> members(String chatId) async => [
    for (final e in _names.entries) CorePerson(id: e.key, name: e.value),
  ];
  @override
  Future<Map<String, Object?>?> kept(String type) async =>
      type != CorePack.mineType
      ? null
      : {
          'images': {
            'leaf': {
              'url': 'mxc://x.org/leaf',
              'usage': ['emoticon'],
            },
          },
        };
  @override
  Future<Map<String, ({String type, CorePack pack})>> packs(
    String chatId,
  ) async => const {};
  @override
  Future<Map<String, Object?>> look(String chatId, String id) async {
    if (id == 'gone') throw StateError('deleted');
    return {
      'sender': _leo,
      'origin_server_ts': _day.millisecondsSinceEpoch,
      'content': {'msgtype': 'm.text', 'body': 'Bring boots'},
    };
  }

  @override
  Future<Map<String, Object?>> linkPreview(String url, DateTime at) async =>
      const {
        'og:title': 'Sunday walks nearby',
        'og:description': 'Ten easy paths, with maps and places to stop.',
      };
  @override
  Future<Uint8List> media(CoreMedia m, {int? px}) async => photo;
  @override
  CoreRoom open(String chatId) => room;
  @override
  Future<CoreMessages> messages(
    String chatId, {
    CoreView view = CoreView.chat,
    String? at,
  }) async {
    opened.add('${view.name} ${at ?? ''}'.trim());
    return switch (view) {
      CoreView.around => old,
      CoreView.pinned => pins,
      _ => chat,
    };
  }
}

final _day = DateTime(2026, 12, 20, 10);

CoreMessage _m(
  String id,
  String who, {
  String text = '',
  CoreKind kind = CoreKind.text,
  int at = 0,
  String? html,
  CoreReply? reply,
  CoreMedia? media,
  String caption = '',
  CorePoll? poll,
  List<CoreReaction> reactions = const [],
  List<String> readers = const [],
  int thread = 0,
  CoreNote? note,
  String? noteWho,
  bool edited = false,
  bool hidden = false,
  bool? sealed,
  CoreMessage? secret,
  CoreSend send = CoreSend.sent,
  Map<String, Object?> extra = const {},
  String? place,
  DateTime? time,
}) => CoreMessage(
  key: id,
  id: id,
  sender: who,
  name: _names[who],
  picture: null,
  words: (kind: kind, text: text),
  html: html,
  reply: reply,
  media: media,
  caption: caption,
  poll: poll,
  reactions: reactions,
  readers: readers,
  threadReplies: thread,
  threadLast: thread == 0 ? null : (kind: CoreKind.text, text: 'Count me in'),
  note: note,
  noteWho: noteWho,
  edited: edited,
  hidden: hidden,
  sealed: sealed,
  secret: secret,
  extra: extra,
  place: place,
  time: time ?? _day.add(Duration(seconds: at * 20)),
  mine: who == _me,
  send: send,
  handle: rust.EventIdEventOrTransactionId(id),
);

CoreMedia _photo(String n, {int w = 1200, int h = 800}) => CoreMedia(
  name: '$n.jpg',
  blur: 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
  mime: 'image/jpeg',
  width: w,
  height: h,
  source: _Source(n),
);

List<CoreMessage> _some() => [
  _m('n1', _leo, kind: CoreKind.notice, note: CoreNote.joined, noteWho: 'Leo'),
  _m('a1', _leo, text: 'Morning! Did the pictures come out?', at: 1),
  _m('a2', _leo, text: 'I only saw two of them', at: 2),
  _m('b1', _me, text: 'They did, sending the good ones', at: 4),
  _m('b2', _me, kind: CoreKind.photo, media: _photo('p1'), at: 5),
  _m('b3', _me, kind: CoreKind.photo, media: _photo('p2'), at: 6),
  _m('b4', _me, kind: CoreKind.photo, media: _photo('p3'), at: 7),
  _m(
    'c1',
    _mia,
    text: 'Plan for Sunday: early start, see keepr.example',
    html:
        '<p>Plan for <b>Sunday</b>:</p><ul><li>early start</li>'
        '<li><i>coffee</i> first</li></ul><blockquote>Bring a jacket'
        '</blockquote><p>see https://keepr.example</p>',
    at: 40,
    thread: 3,
    reactions: const [
      CoreReaction('👍', [_leo, _me]),
      CoreReaction('🎉', [_leo]),
    ],
  ),
  _m(
    'd1',
    _me,
    text: 'Sunday works for me',
    at: 60,
    edited: true,
    reply: const CoreReply(
      id: 'a1',
      sender: _leo,
      name: 'Leo',
      words: (kind: CoreKind.text, text: 'Morning! Did the pictures come out?'),
    ),
  ),
  _m(
    'v1',
    _leo,
    kind: CoreKind.voice,
    at: 80,
    media: CoreMedia(
      name: 'Voice message.ogg',
      mime: 'audio/ogg',
      length: const Duration(seconds: 14),
      wave: [for (var i = 0; i < 60; i++) (i * 137) % 1024],
      source: _Source('v'),
    ),
  ),
  _m(
    'f1',
    _leo,
    kind: CoreKind.file,
    text: 'route.pdf',
    at: 81,
    media: CoreMedia(name: 'route.pdf', size: 482000, source: _Source('f')),
  ),
  _m('x1', _mia, kind: CoreKind.deleted, at: 100),
  _m(
    'q1',
    _mia,
    kind: CoreKind.poll,
    text: 'Where to?',
    at: 102,
    poll: const CorePoll(
      question: 'Where to?',
      answers: [
        CorePollAnswer('1', 'The hills', {_leo, _me}),
        CorePollAnswer('2', 'The lake', {_mia}),
      ],
      most: 1,
      ended: false,
      open: true,
    ),
  ),
  _m('z1', _me, text: 'The hills then', at: 130, readers: const [_leo]),
];

void main() {
  final shots = Platform.environment['KEEPR_SHOTS'];
  late Uint8List photo;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init(loadWebConfigFile: false);
    // it has a test of its own
    await VibeBuddy.set(on: false);
    Future<void> font(String family, String path) async {
      final f = File(path);
      if (!f.existsSync()) return;
      final l = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }

    await font(
      'LexendDeca',
      'assets/fonts/LexendDeca-Regular.ttf',
    );
    for (final f in const [
      ('PermanentMarker', 'PermanentMarker-Regular'),
      ('LuckiestGuy', 'LuckiestGuy-Regular'),
      ('Bangers', 'Bangers-Regular'),
      ('CaveatBrush', 'CaveatBrush-Regular'),
    ]) {
      await font(f.$1, 'assets/fonts/stickers/${f.$2}.ttf');
    }
    await AppSettings.vibeBootIntro.setItem(false);
    // closing a chat lets the screen turn off again
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
          'dev.flutter.pigeon.wakelock_plus_platform_interface'
          '.WakelockPlusApi.toggle',
          (_) async =>
              const StandardMessageCodec().encodeMessage(<Object?>[null]),
        );
    final icons = Platform.environment['KEEPR_ICONS'];
    if (icons != null) await font('MaterialIcons', icons);
    await font('KeeprIcons', 'assets/fonts/KeeprIcons.ttf');
    // something to see where a photo is
    final r = ui.PictureRecorder();
    ui.Canvas(r).drawRect(
      const Rect.fromLTWH(0, 0, 300, 200),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(300, 200), [
          const Color(0xFFE58A5B),
          const Color(0xFF3B5B8C),
        ]),
    );
    final image = await r.endRecording().toImage(300, 200);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    photo = png!.buffer.asUint8List();
  });

  Future<_Account> chat(
    WidgetTester tester, {
    List<CoreMessage>? all,
    List<CoreMessage> old = const [],
    List<String> pinned = const [],
    String? unread,
    bool light = false,
    bool direct = false,
    ColorScheme? colours,
  }) async {
    tester.view.physicalSize = const Size(1200, 2500);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final account = _Account(
      _Messages(all ?? _some())..unreadFrom = unread,
      photo,
      old: old,
    );
    account.room.pinned = pinned;
    account.pins.all = [
      for (final m in all ?? _some())
        if (pinned.contains(m.id)) m,
    ];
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
            colorScheme: colours ?? VibeLight.picked.tint(ColorScheme.fromSeed(
              seedColor: const Color(0xFF7A5CC0),
              brightness: light ? Brightness.light : Brightness.dark,
            )),
          ),
          builder: (_, child) => VibeNoticeHost(child: child!),
          home: CoreChatPage(
            account: account,
            chat: direct
                ? const CoreChat(
                    id: '!c',
                    name: 'Leo',
                    members: 2,
                    direct: true,
                    person: _leo,
                  )
                : const CoreChat(id: '!c', name: 'Sunday walk', members: 3),
          ),
        ),
      ),
    );
    return account;
  }

  Future<void> settle(WidgetTester tester) async {
    // pictures are read outside the test's own clock
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    for (var i = 0; i < 36; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('all')),
      );
      final image = await box.toImage(pixelRatio: 1.2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/chat$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Finder words(String t) => find.textContaining(t, findRichText: true);

  testWidgets('shows every kind of message', (tester) async {
    final a = await chat(tester, pinned: ['a1'], unread: 'c1');
    await settle(tester);
    await shot(tester, '1-chat');
    expect(find.text('Admin'), findsWidgets);
    expect(find.text('WAVE'), findsWidgets);
    expect(tester.takeException(), isNull);
    expect(a.chat.done, contains('read'));
    expect(words('Seen by Leo'), findsOneWidget);
    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('Deleted by Mia'), findsWidgets);
    expect(find.textContaining('Leo: Morning!'), findsOneWidget);

    await tester.tap(find.text('The lake'));
    await tester.pump();
    expect(a.chat.done, contains('vote 2'));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 700));
    await settle(tester);
    await shot(tester, '2-older');
    expect(tester.takeException(), isNull);
    expect(find.byType(CoreUnreadLine), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await settle(tester);
    await shot(tester, '3-top');
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('Leo joined'), findsOneWidget);
    expect(find.byType(CoreChatIntro), findsOneWidget);
  });

  testWidgets('files and words dropped on a chat wait in its box', (
    tester,
  ) async {
    final a = await chat(tester);
    // nothing stays for the next test
    addTearDown(() async {
      VibePendingFiles.waitingFor(CoreTextBox.filesOf(a.id, '!c', null)).clear();
      await AppSettings.store.remove(CoreTextBox.keyOf('!c', null));
    });
    await settle(tester);
    Future<void> native(String what, [Object? args]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'vibe/drop',
        const StandardMethodCodec().encodeMethodCall(MethodCall(what, args)),
        (_) {},
      );
      await settle(tester);
    }

    expect(find.text('Drop here'), findsNothing);
    await native('enter');
    expect(find.text('Drop here'), findsOneWidget);
    await shot(tester, 'd1-drop');
    await native('exit');
    expect(find.text('Drop here'), findsNothing);
    await native('enter');
    await native('drop', [
      {'path': '/tmp/route.pdf', 'mime': 'application/pdf', 'name': 'route.pdf'},
    ]);
    expect(find.text('Drop here'), findsNothing);
    expect(find.byType(VibePendingFilesStrip), findsOneWidget);
    await shot(tester, 'd2-dropped');
    await native('words', 'from another app');
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .any((e) => e.controller.text.contains('from another app')),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    // it keeps its words as it closes, before they're cleared
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  for (final b in Brightness.values) {
    testWidgets('classic, ${b.name}', (tester) async {
      await classicLook(true);
      addTearDown(() => classicLook(false));
      await chat(tester, colours: classicColours(b));
      await settle(tester);
      await shot(tester, 'k1-${b.name}');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 700));
      await settle(tester);
      await shot(tester, 'k2-${b.name}');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
      await settle(tester);
      await shot(tester, 'k3-${b.name}');
      expect(tester.takeException(), isNull);
    });
  }

  Future<_Account> tablet(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final account = _Account(_Messages(_some()), photo);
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
          home: CorePanes(
            account: account,
            home: VibeCoreHome(
              account: account,
              numbers: const SizedBox(height: 10),
              onSignOut: () {},
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await settle(tester);
    return account;
  }

  final inList = find.byType(CoreChatRow);
  Finder row(String name) => find.descendant(of: inList, matching: find.text(name));
  Rect chatAt(WidgetTester tester) =>
      tester.getRect(find.byType(CustomScrollView).first);

  testWidgets('a tablet on its side: the chat beside the list', (tester) async {
    await tablet(tester, const Size(1280, 800));
    expect(find.text('Pick up where you left off'), findsOneWidget);
    await shot(tester, 't1-nothing');

    await tester.tap(row('Sunday walk'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    // the list is still there, its row marked, and no Back is needed
    expect(tester.widget<CoreChatRow>(inList.first).picked, isTrue);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    final wide = chatAt(tester);
    expect(wide.left, greaterThanOrEqualTo(360));
    await shot(tester, 't2-chat');

    await tester.tap(find.byTooltip('More').last);
    await settle(tester);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Disappearing messages'), findsOneWidget);
    expect(chatAt(tester).width, lessThan(wide.width - 300));
    expect(tester.takeException(), isNull);
    await shot(tester, 't3-details');

    await tester.tap(find.byTooltip('Search').last);
    await settle(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(CoreFound),
        matching: find.byType(TextField),
      ),
      'sunday',
    );
    await settle(tester);
    await settle(tester);
    expect(find.text('Details'), findsNothing);
    await shot(tester, 't4-search');
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(CoreFound),
        matching: words('unday'),
      ),
      findsWidgets,
    );

    // Escape closes one thing at a time
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(CoreFound), findsNothing);
    expect(chatAt(tester).width, wide.width);

    // a thread, with the chat beside it
    await tester.tap(find.textContaining('replies').first);
    await settle(tester);
    expect(find.byType(CoreChatPage), findsNWidgets(2));
    expect(find.text('Thread'), findsWidgets);
    expect(tester.takeException(), isNull);
    await shot(tester, 't5-thread');
    await tester.tap(find.byTooltip('Close').last);
    await settle(tester);
    expect(find.byType(CoreChatPage), findsOneWidget);

    // another chat takes its place
    await tester.tap(row('Arjun'));
    await settle(tester);
    expect(find.byType(CoreChatPage), findsOneWidget);
    expect(find.text('Message Arjun'), findsOneWidget);

    // the phone's Back closes the chat, not the app
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(CoreChatPage), findsNothing);
    expect(find.text('Pick up where you left off'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // pages open there too
    await tester.tap(find.byTooltip('New chat'));
    await settle(tester);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Start something'), findsWidgets);
    await shot(tester, 't6-start');
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings on a tablet: the list and its page', (tester) async {
    await tablet(tester, const Size(1280, 800));
    await tester.tap(find.byTooltip('More').first);
    await settle(tester);
    expect(find.text('Settings'), findsWidgets);
    expect(find.byType(CoreMePage), findsOneWidget);
    expect(inList, findsNothing);
    await shot(tester, 'ta-settings');
    await tester.tap(find.text('Security & encryption').first);
    await settle(tester);
    expect(find.byType(CoreMePage), findsNothing);
    expect(find.text('Privacy'.toUpperCase()), findsOneWidget);
    // beside its list a page needs no Back; one over it does
    expect(find.byTooltip('Back'), findsNothing);
    await shot(tester, 'tb-security');
    await tester.tap(find.text('Blocked people'));
    await settle(tester);
    expect(find.byTooltip('Back'), findsOneWidget);
    await tester.tap(find.byTooltip('Close').first);
    await settle(tester);
    expect(find.text('Chats'), findsOneWidget);
    expect(find.text('Pick up where you left off'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tablet upright: details slide over the chat', (tester) async {
    await tablet(tester, const Size(800, 1280));
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final before = chatAt(tester);
    await shot(tester, 't7-upright');
    await tester.tap(find.byTooltip('More').last);
    await settle(tester);
    expect(find.text('Details'), findsOneWidget);
    expect(chatAt(tester), before);
    await shot(tester, 't8-upright-details');
    // Back closes only what's on top
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Details'), findsNothing);
    expect(find.byType(CoreChatPage), findsOneWidget);

    // turned on its side the same chat stays, with what's written in it
    await tester.enterText(find.byType(TextField).last, 'half a word');
    tester.view.physicalSize = const Size(1280, 800);
    await settle(tester);
    expect(find.text('half a word'), findsOneWidget);
    // a window as narrow as a phone shows only the chat, with its Back
    tester.view.physicalSize = const Size(420, 800);
    await settle(tester);
    expect(find.text('half a word'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.byType(CoreChatPage), findsNothing);
    expect(find.text('Chats'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // the other tests start with an empty box
    await AppSettings.store.remove(CoreTextBox.keyOf('!c', null));
  });

  testWidgets('Bujji on a tablet', (tester) async {
    const sensors = 'dev.fluttercommunity.plus/sensors';
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel('$sensors/method'),
        (_) async => null,
      )
      ..setMockStreamHandler(
        const EventChannel('$sensors/user_accel'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    await VibeBuddy.set(on: true);
    addTearDown(() => VibeBuddy.set(on: false));
    await tablet(tester, const Size(1280, 800));
    expect(find.byType(VibeBuddyFace), findsOneWidget);
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    // above the text box, not at the edge of the pane; only one of them
    // while a thread is open beside the chat
    final face = tester.getRect(find.byType(VibeBuddyFace).last);
    final box = tester.getRect(find.byType(TextField).last);
    expect(face.left, greaterThan(box.left - 60));
    expect(face.bottom, lessThanOrEqualTo(box.top + 20));
    final faces = find.byType(VibeBuddyFace).evaluate().length;
    await tester.tap(find.textContaining('replies').first);
    await settle(tester);
    expect(find.byType(VibeBuddyFace).evaluate().length, faces);
    await shot(tester, 'ta-bujji');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('a real keyboard and a mouse', (tester) async {
    final a = await tablet(tester, const Size(1280, 800));
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    final box = find.byType(TextField).last;
    await tester.enterText(box, 'by keyboard');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(tester);
    expect(a.chat.done, isNot(contains('send by keyboard')));
    await tester.enterText(box, 'by keyboard');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(a.chat.done, contains('send by keyboard'));

    await tester.tap(words('The hills then'), buttons: kSecondaryButton);
    await settle(tester);
    expect(find.text('Copy'), findsOneWidget);
    // the cards stay beside the message, inside the chat
    expect(tester.getRect(find.text('Copy')).left, greaterThan(600));
    await shot(tester, 't9-menu');
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping left on the home opens the last chat again', (
    tester,
  ) async {
    await tablet(tester, const Size(420, 900));
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    expect(find.byType(CoreChatPage), findsOneWidget);
    await tester.tap(find.byTooltip('Back').first);
    await settle(tester);
    expect(find.byType(CoreChatPage), findsNothing);
    // to the right does nothing
    await tester.dragFrom(const Offset(120, 700), const Offset(200, 0));
    await settle(tester);
    expect(find.byType(CoreChatPage), findsNothing);
    await tester.dragFrom(const Offset(350, 700), const Offset(-200, 0));
    await settle(tester);
    expect(find.byType(CoreChatPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the last chat follows the finger, and goes back down', (
    tester,
  ) async {
    await tablet(tester, const Size(420, 900));
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    await tester.tap(find.byTooltip('Back').first);
    await settle(tester);
    final finger = await tester.startGesture(const Offset(380, 700));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-105, 0));
    await tester.pump();
    await tester.pump();
    final page = find.byType(CoreChatPage);
    expect(page, findsOneWidget);
    final at = tester.getTopLeft(page).dy;
    expect(at, inInclusiveRange(550, 800));
    await shot(tester, 'd0-finger');
    await finger.moveBy(const Offset(-42, 0));
    await tester.pump();
    expect(tester.getTopLeft(page).dy, closeTo(at - 90, 2));
    // back to where it began: it isn't opened
    await finger.moveBy(const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 600));
    await finger.up();
    await settle(tester);
    expect(page, findsNothing);
    // far enough: it's a page like any other, and closes like one
    await tester.dragFrom(const Offset(390, 700), const Offset(-300, 0));
    await settle(tester);
    expect(tester.getTopLeft(page), Offset.zero);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Back').first);
    await settle(tester);
    expect(page, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chat you leave docks', (tester) async {
    CoreDock.close();
    addTearDown(CoreDock.close);
    final account = await tablet(tester, const Size(420, 900));
    final page = find.byType(CoreChatPage);
    final strip = find.byType(CoreDockStrip);
    Finder of(String name) => find
        .byWidgetPredicate((w) => w is CoreDockStrip && w.chat.name == name)
        .hitTestable();
    await tester.tap(row('Sunday walk'));
    await settle(tester);
    // pulled down by its top it closes and waits on the home
    await tester.dragFrom(const Offset(210, 30), const Offset(0, 600));
    await settle(tester);
    expect(page, findsNothing);
    expect(CoreDock.docked.value, account.chats.all.first.id);
    expect(strip, findsOneWidget);
    await shot(tester, 'd1-home');

    // in another chat it's under the text box
    await tester.tap(row('Book club'));
    await settle(tester);
    expect(strip.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'd2-chat');

    // tapped, the two change places
    await tester.tap(strip.hitTestable());
    await settle(tester);
    expect(of('Book club'), findsOneWidget);
    await tester.tap(of('Book club'));
    await settle(tester);
    // that chat was still open below: no second page of it
    expect(find.byType(CoreChatPage, skipOffstage: false), findsOneWidget);
    expect(of('Sunday walk'), findsOneWidget);

    // put away
    await tester.tap(find.byTooltip('Put away').hitTestable());
    await settle(tester);
    expect(strip, findsNothing);
    // and closing a chat the usual way docks nothing
    await tester.tap(find.byTooltip('Back').first);
    await settle(tester);
    expect(CoreDock.docked.value, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a call is a card: Join while it goes on', (tester) async {
    const link =
        'https://call.element.io/room/#/x?roomId=!r:x&password=secret';
    CoreMessage call(String id, String who, Map<String, Object?> what) => _m(
      id,
      who,
      text: 'Video call · join: $link',
      extra: {'chat.keepr.call': what},
      time: DateTime.now(),
    );
    await chat(
      tester,
      all: [
        _m('w', _leo, text: 'Got a minute?', time: DateTime.now()),
        call('k1', _leo, const {'url': link, 'video': false, 'ended': true}),
        call('k2', _leo, const {'url': link, 'video': true}),
      ],
    );
    await settle(tester);
    expect(find.text('Voice call ended'), findsOneWidget);
    expect(find.text('Video call'), findsOneWidget);
    expect(find.text('Join'), findsOneWidget);
    // the link has the call's key in it: it's never shown
    expect(words('element.io'), findsNothing);
    await shot(tester, 'm-call');
    expect(tester.takeException(), isNull);
  });

  test("a call's message in the list has no link", () {
    final s = coreShow((
      kind: CoreKind.text,
      text: 'Voice call · join: https://call.element.io/room/#/a?password=b',
    ));
    expect((s.icon, s.text), (KeeprIcons.call, 'Voice call'));
    expect(
      coreShow((kind: CoreKind.text, text: 'Video call ended')).text,
      'Video call ended',
    );
    const own = 'Voice call at 8?';
    expect(coreShow((kind: CoreKind.text, text: own)).icon, isNull);
  });

  testWidgets('the day shows while scrolling', (tester) async {
    await chat(
      tester,
      all: [
        for (var i = 0; i < 80; i++)
          _m('m$i', i % 3 == 0 ? _me : _leo, text: 'line $i', at: i * 20),
      ],
    );
    await settle(tester);
    double seen() => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byType(VibeDatePill),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;
    expect(seen(), 0);
    final finger = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(seen(), 1);
    await tester.pump(const Duration(milliseconds: 100));
    await shot(tester, 'l-day');
    await finger.up();
    await settle(tester);
    expect(seen(), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('light', (tester) async {
    await chat(tester, light: true);
    await settle(tester);
    await shot(tester, '4-light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing hands over to the message', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    a.room.typing = [_mia];
    a.room.heard.add(null);
    await settle(tester);
    await shot(tester, '5-typing');
    expect(find.text('Mia is typing'), findsOneWidget);
    a.room.typing = [];
    a.room.heard.add(null);
    await tester.pump(const Duration(seconds: 1));
    // still there: the message is on its way
    expect(find.text('Mia is typing'), findsOneWidget);
    a.chat.add(_m('new', _mia, text: 'On my way', at: 140));
    await settle(tester);
    expect(find.text('Mia is typing'), findsNothing);
    expect(words('On my way'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('their own typing indicator, and yours', (tester) async {
    await VibeTypingStyle.keep(
      const VibeTypingStyle(emojis: ['☕'], text: 'is on it…'),
    );
    final a = await chat(tester, direct: true);
    await settle(tester);
    a.room.set[VibeTypingStyle.type] = [
      (
        key: _leo,
        sender: _leo,
        content: const {
          'emojis': ['🔥', '✨'],
          'text': 'is cooking up a reply…',
          'animation': 'wave',
        },
      ),
    ];
    a.room.typing = [_leo];
    a.room.heard.add(null);
    // their emojis never stop moving
    await settle(tester);
    await shot(tester, '5-typing-own');
    expect(find.byType(VibeTypingEmojis), findsOneWidget);
    expect(find.text('is cooking up a reply…'), findsOneWidget);
    // yours went into this chat when it opened
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    final b = await chat(tester, direct: true);
    await settle(tester);
    final mine = b.room.states(VibeTypingStyle.type).single;
    expect(mine.key, _me);
    expect(mine.content['text'], 'is on it…');
    await VibeTypingStyle.keep(const VibeTypingStyle());
    expect(tester.takeException(), isNull);
  });

  testWidgets('words as a sticker', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    final box = find.byType(TextField).last;
    await tester.enterText(box, 'Good job');
    await settle(tester);
    await shot(tester, 'e2-stickers');
    final row = find.descendant(
      of: find.byType(VibeTextStickerRow),
      matching: find.byType(GestureDetector),
    );
    expect(row, findsWidgets);
    await tester.tap(row.first);
    await settle(tester);
    await settle(tester);
    final (f, how) = a.chat.files.single;
    expect(f.sticker, isTrue);
    expect(f.name, 'Good job.png');
    expect(f.width, greaterThan(50));
    expect(how.extra['chat.keepr.sticker_text'], 'Good job');
    expect(tester.widget<TextField>(box).controller!.text, isEmpty);
    // switched off: only the words
    await AppSettings.vibeTextStickers.setItem(false);
    await tester.enterText(box, 'Well done');
    await settle(tester);
    expect(row, findsNothing);
    await tester.enterText(box, '');
    await AppSettings.vibeTextStickers.setItem(true);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('emojis in the chat move', (tester) async {
    // red, then blue, over and over
    final webp = base64Decode(
      'UklGRoQJAABXRUJQVlA4WAoAAAASAAAA/wEA/wEAQU5JTQYAAAAAAAAAAABBTk1GqA'
      'QAAAoAAAoAANgBANgBAMgAAAJWUDhMjwQAAC/YAXYQDxDzH/MfDMqtbbu2ooVvEgKh'
      'EBqERiiEQNNzJO6926xZ+zwjlRTRfzgA2LZt0F2JvAAqQwR/SZIkSZIkSZIkSV/XWu'
      '8lSZIkSZIkSZIktb5+r7XW+oR9cZ/f1rp8fvB/fV4r+HzF/K/1r2726yeQ/O9KPr1f'
      'X1aGd/71eBnIEichOBVxy70722zejW3+XsJHG9Yqfb7w/V370/d37U9ndCXYSsgKLZ'
      '2ErNDSq6FcS7as1aSurNWknpX6gmelvmBZ6Sw4VjoLjpXOgmOls2BY6S14RFSXUvcc'
      'ypGdS66aUa0d/Z29je2d3Y19RvZY2d3Z3djd2d3Y3dnd2NzZ39hlc5fRvZ39jX3h9+'
      'Tfi+wHuk6x6onWinQEdiIdgZ1IR2An0hHYiXQEdiIdgY1IT2A90hPYK1b9klWP9ATW'
      'Iz2BvWLVL1n1XJ5U5VyuVNVcrlTVXK5UdfV6FFzN5UpVzeVKVc3lSlXM5UtVy+VLVc'
      'vlS1XL5UtVVb5L/TVa+YhVo5WPWDVa+YhVopWTWBVaOYnFokJJJykrlHSSskJJJykr'
      'lHSSskJJJykrlHSSskBJLylzWnmJxSKnpJeUOSW9pMwp6SVlTkkvKVnkdPYSOqezl9'
      'Apnd2EZpHR2U3ojM5uQmd0dhOaRSYFtxgyOrsJndHZTWgWmRTcYkjo7Cc0i1gKfjHE'
      'UvCLgUUsBb8YYin4xcAilpFfSCxiGfmFFMvILyQWoYwIIbGIJEiIMJIRISQWkQQJEb'
      'KIJEiIkEUkQUKELCL5EgJmEcmXEDCLQL6MgFlcpc+In8VV+oz4WVylz4ifxVX6jPjn'
      '4lo2mMLB4lo2mMLB4lo2mMIxF5eSQxUdFueSQxWduTiXK6pgzcW51FHFbi7OpY4qdn'
      'NxLpNUoZyLc4mliuxcnEssVWT3jFNp54r7XBylnSvue8ZxLHAHw+3FcRxxB9LtxXEM'
      'cgfh7cVx/HIH8H2F4yED96DhMcLxEIl7kPS8wr+HwOSD4P8Pgn2M9LQC+1zyMcL9/F'
      'rQffX65H31uvd99X7K7X2vbc/vh97c96z3fK9gz/c39nxPZs/3kfZ872vP9+vm3kXc'
      '8r3NuXdc597p3fP957l3xefejZ/bCzC392Fsr8fc3pa5vTxze5fm9mrN7U1j++nm9g'
      'CO7Xlk+zTn9pbO7aVl+3/n9iyzfdZze8PRfva5PfisbwDrVzDXY4H1hWD9KOZ6aKC+'
      'H6zfyFyPFNbXhfWTYX1s5nrvsH5BqE8R64/E+jKxflCsDxXrfzXXs4v1GUP9zVhfNd'
      'bPjfWRY/3rWN881q+P9QlE/QlZX0TWj5H1gWT9J1nfS9ZvE/X5ZP1FWV9T1k+V9XFl'
      '/WNZ31rUL5f16WX9gVlfYtYPmfVhRv2fWd9p1u+a9dlm/b1ZX3HUz5z1UWf921nfeN'
      'avHvXJZ/352bkA7DwCdg4COn+BnfvAzptg51yg8zXYuR7sPBF2jgk6P4Wd28LOi0Hn'
      '1LDzcdi5POw8IHQOETv/CJ27xM57YudMofOt2Lla6Dwvdo4YOr+MnZuGzmtD58T9V+'
      'fToXPxBABBTk1GqAQAAAoAAAoAANgBANgBAMgAAABWUDhMjwQAAC/YAXYQDxAx//Mf'
      'DMqtbbu2ooVvEgKhEBqERiiEQNNzJO6926xZ+zwjlRTRfzgA2LZt0F2JvAAqQwR/SZ'
      'IkSZIkSZIkSV/XWu8lSZIkSZIkSZIktb5+r7XW+oR9cZ/f1rp8fvB/fV4r+HzF/K/1'
      'r2726yeQ/O9KPr1fX1aGd/71eBnIEichOBVxy70722zejW3+XsJHG9Yqfb7w/V370/'
      'd37U9ndCXYSsgKLZ2ErNDSq6FcS7as1aSurNWknpX6gmelvmBZ6Sw4VjoLjpXOgmOl'
      's2BY6S14RFSXUvccypGdS66aUa0d/Z29je2d3Y19RvZY2d3Z3djd2d3Y3dnd2NzZ39'
      'hlc5fRvZ39jX3h9+Tfi+wHuk6x6onWinQEdiIdgZ1IR2An0hHYiXQEdiIdgY1IT2A9'
      '0hPYK1b9klWP9ATWIz2BvWLVL1n1XJ5U5VyuVNVcrlTVXK5UdfV6FFzN5UpVzeVKVc'
      '3lSlXM5UtVy+VLVcvlS1XL5UtVVb5L/TVa+YhVo5WPWDVa+YhVopWTWBVaOYnFokJJ'
      'JykrlHSSskJJJykrlHSSskJJJykrlHSSskBJLylzWnmJxSKnpJeUOSW9pMwp6SVlTk'
      'kvKVnkdPYSOqezl9Apnd2EZpHR2U3ojM5uQmd0dhOaRSYFtxgyOrsJndHZTWgWmRTc'
      'Ykjo7Cc0i1gKfjHEUvCLgUUsBb8YYin4xcAilpFfSCxiGfmFFMvILyQWoYwIIbGIJE'
      'iIMJIRISQWkQQJEbKIJEiIkEUkQUKELCL5EgJmEcmXEDCLQL6MgFlcpc+In8VV+oz4'
      'WVylz4ifxVX6jPjn4lo2mMLB4lo2mMLB4lo2mMIxF5eSQxUdFueSQxWduTiXK6pgzc'
      'W51FHFbi7OpY4qdnNxLpNUoZyLc4mliuxcnEssVWT3jFNp54r7XBylnSvue8ZxLHAH'
      'w+3FcRxxB9LtxXEMcgfh7cVx/HIH8H2F4yED96DhMcLxEIl7kPS8wr+HwOSD4P8Pgn'
      '2M9LQC+1zyMcL9/FrQffX65H31uvd99X7K7X2vbc/vh97c96z3fK9gz/c39nxPZs/3'
      'kfZ872vP9+vm3kXc8r3NuXdc597p3fP957l3xefejZ/bCzC392Fsr8fc3pa5vTxze5'
      'fm9mrN7U1j++nm9gCO7Xlk+zTn9pbO7aVl+3/n9iyzfdZze8PRfva5PfisbwDrVzDX'
      'Y4H1hWD9KOZ6aKC+H6zfyFyPFNbXhfWTYX1s5nrvsH5BqE8R64/E+jKxflCsDxXrfz'
      'XXs4v1GUP9zVhfNdbPjfWRY/3rWN881q+P9QlE/QlZX0TWj5H1gWT9J1nfS9ZvE/X5'
      'ZP1FWV9T1k+V9XFl/WNZ31rUL5f16WX9gVlfYtYPmfVhRv2fWd9p1u+a9dlm/b1ZX3'
      'HUz5z1UWf921nfeNavHvXJZ/352bkA7DwCdg4COn+BnfvAzptg51yg8zXYuR7sPBF2'
      'jgk6P4Wd28LOi0Hn1LDzcdi5POw8IHQOETv/CJ27xM57YudMofOt2Lla6Dwvdo4YOr'
      '+MnZuGzmtD58T9V+fToXPxBAA='
    );
    final dir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('emoji'),
    );
    addTearDown(() => dir!.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir!.path,
        );
    final before = VibeEmojiFiles.fetch;
    addTearDown(() => VibeEmojiFiles.fetch = before);
    VibeEmojiFiles.fetch = (_) async => http.Response.bytes(webp, 200);
    final a = await chat(
      tester,
      all: [
        _m('e1', _leo, text: '\u{1F602}', at: 1),
        _m('e2', _me, text: 'See you \u{1F44B}', at: 20),
      ],
    );
    await settle(tester);
    // and one that comes while the chat is open
    a.chat.add(_m('e3', _leo, text: '\u{1F525}\u{1F525}', at: 40));
    await settle(tester);
    await settle(tester);

    // what each of them shows, looked at a few times
    final seen = <int, Set<int>>{};
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 110));
      final all = find
          .descendant(
            of: find.byType(VibeAnimatedEmoji),
            matching: find.byType(RawImage),
          )
          .evaluate()
          .toList();
      for (final (n, e) in all.indexed) {
        final image = (e.widget as RawImage).image;
        if (image == null) continue;
        final data = await tester.runAsync(() => image.toByteData());
        (seen[n] ??= {}).add(Object.hashAll(data!.buffer.asUint32List()));
      }
    }
    // ignore: avoid_print
    print('EMOJI $seen');
    await shot(tester, 'l3-emoji');
    expect(seen, hasLength(4));
    for (final s in seen.values) {
      expect(s.length, greaterThan(1), reason: 'an emoji stands still');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('low data mode, and moving pictures standing still', (
    tester,
  ) async {
    await AppSettings.vibeLowData.setItem(true);
    final a = await chat(
      tester,
      all: [
        _m('l1', _leo, kind: CoreKind.photo, media: _photo('l1'), at: 1),
        _m('l2', _me, kind: CoreKind.photo, media: _photo('l2'), at: 90),
      ],
    );
    await settle(tester);
    await shot(tester, 'l1-low');
    // theirs waits, yours is there
    expect(find.byType(VibeLoadButton), findsOneWidget);
    await tester.tap(find.byIcon(KeeprIcons.download));
    await settle(tester);
    expect(find.byType(VibeLoadButton), findsNothing);
    await AppSettings.vibeLowData.setItem(false);

    final still = find.byWidgetPredicate(
      (w) => w is Image && w.image is CoreStill,
    );
    a.chat.add(
      _m(
        'g1',
        _leo,
        kind: CoreKind.photo,
        at: 200,
        media: CoreMedia(
          name: 'cat.gif',
          mime: 'image/gif',
          animated: true,
          width: 300,
          height: 200,
          source: _Source('g1'),
        ),
      ),
    );
    await settle(tester);
    expect(still, findsNothing);
    await AppSettings.autoplayImages.setItem(false);
    CoreChatSettingsPage.changed.value++;
    await settle(tester);
    expect(still, findsOneWidget);
    await shot(tester, 'l2-still');
    await AppSettings.autoplayImages.setItem(true);
    expect(tester.takeException(), isNull);
  });

  test('what goes to the gallery by itself', () async {
    final kept = <String>[];
    VibeMediaSaver.fake = (_, name, photo) async =>
        kept.add('${photo ? 'photo' : 'video'} $name');
    void came(
      String id,
      Map<String, Object?> c, {
      Duration ago = Duration.zero,
    }) => VibeMediaSaver.came(
      id,
      c,
      DateTime.now().subtract(ago),
      () async => Uint8List(1),
    );
    const one = {'msgtype': 'm.image', 'body': 'a.jpg'};
    // off unless you want it
    came('0', one);
    await AppSettings.vibeSaveMedia.setItem(true);
    came('1', one);
    came('1', one);
    came('2', const {'msgtype': 'm.video', 'body': 'b.mp4'});
    came('3', const {...one, 'chat.keepr.view_once': true});
    came('4', const {...one, 'chat.keepr.sticker': true});
    came('5', one, ago: const Duration(hours: 1));
    came('6', const {'msgtype': 'm.text', 'body': 'hi'});
    came('7', const {
      ...one,
      'info': {'size': 90000000},
    });
    await AppSettings.vibeLowData.setItem(true);
    came('8', one);
    await AppSettings.vibeLowData.setItem(false);
    await VibeMediaSaver.inTurn(() async {});
    expect(kept, ['photo a.jpg', 'video b.mp4']);
    await AppSettings.vibeSaveMedia.setItem(false);
    VibeMediaSaver.fake = null;
  });

  testWidgets('reading older ones stays put when new ones come', (
    tester,
  ) async {
    final all = [
      for (var i = 0; i < 80; i++) _m('m$i', i % 3 == 0 ? _me : _leo, text: 'line $i', at: i * 20),
    ];
    final a = await chat(tester, all: all);
    await settle(tester);
    expect(words('line 79'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1500));
    await settle(tester);
    final seen = tester
        .widgetList<CoreMessageRow>(find.byType(CoreMessageRow))
        .map((r) => r.m)
        .toList();
    final one = seen[seen.length ~/ 2];
    final before = tester.getTopLeft(find.byKey(ValueKey(one.key)));
    a.chat.add(_m('late1', _leo, text: 'a late one', at: 1700));
    a.chat.add(_m('late2', _leo, text: 'and another', at: 1800));
    await settle(tester);
    expect(tester.getTopLeft(find.byKey(ValueKey(one.key))), before);
    expect(find.text('2'), findsOneWidget);
    await shot(tester, '6-scrolled');
    // and back down to the newest
    await tester.tap(find.bySemanticsLabel('Jump to present'));
    await settle(tester);
    expect(words('and another'), findsOneWidget);
    expect(find.text('2'), findsNothing);
    a.chat.add(_m('late3', _leo, text: 'right here', at: 1900));
    await settle(tester);
    expect(words('right here'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an answer leads to a message far back', (tester) async {
    final a = await chat(
      tester,
      all: [
        _m('a', _leo, text: 'hello', at: 3000),
        _m(
          'b',
          _me,
          text: 'yes',
          at: 3100,
          reply: const CoreReply(
            id: 'o5',
            sender: _leo,
            name: 'Leo',
            words: (kind: CoreKind.text, text: 'the old question'),
          ),
        ),
      ],
      old: [
        for (var i = 0; i < 30; i++)
          _m('o$i', _leo, text: i == 5 ? 'the old question' : 'old $i', at: i * 20),
      ],
    );
    await settle(tester);
    await tester.tap(words('the old question'));
    await settle(tester);
    expect(a.opened, contains('around o5'));
    expect(words('the old question'), findsOneWidget);
    expect(words('yes'), findsNothing);
    await shot(tester, '7-around');
    await tester.tap(find.bySemanticsLabel('Jump to present'));
    await settle(tester);
    expect(words('yes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a device its owner has not confirmed', (tester) async {
    final a = await chat(tester);
    a.odd = const [CorePerson(id: _leo, name: 'Leo')];
    a.sure = const CoreTrust(confirmed: true, unsure: 1);
    await settle(tester);
    // looked at again when something was compared
    a.confirm.heard.add(null);
    await settle(tester);
    await shot(tester, 'k-notice');
    expect(find.text("Leo's device isn't confirmed"), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await settle(tester);
    await shot(tester, 'j-shield');
    await tester.tap(find.byTooltip("Leo's device isn't confirmed"));
    await settle(tester);
    expect(find.text('1 device not confirmed'), findsOneWidget);
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('their status and the time where they are', (tester) async {
    final a = await chat(tester, direct: true);
    a.statuses.all[_leo] = CoreStatus({
      'emoji': '🌿',
      'text': 'On a walk',
      'tz_offset': DateTime.now().timeZoneOffset.inMinutes,
    });
    a.statuses.heard.add(null);
    await settle(tester);
    // also when it's the same time as here
    expect(find.textContaining(RegExp(r'\d.* there$')), findsOneWidget);
    expect(find.text('🌿 On a walk'), findsOneWidget);
    await shot(tester, 'k-status');
    // folded to its emoji, and back
    await tester.tap(find.text('🌿 On a walk'));
    await settle(tester);
    expect(find.text('🌿 On a walk'), findsNothing);
    expect(find.text('🌿'), findsOneWidget);
    await tester.tap(find.text('🌿'));
    await settle(tester);
    expect(find.text('🌿 On a walk'), findsOneWidget);
    // hidden from you: neither
    a.statuses.all[_leo] = CoreStatus({'hidden': true});
    a.statuses.heard.add(null);
    await settle(tester);
    expect(find.textContaining('On a walk'), findsNothing);
    expect(find.textContaining(RegExp(r'\d.* there$')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("someone's page", (tester) async {
    final a = await chat(tester);
    a.statuses.all[_leo] = CoreStatus({
      'text': 'Blue Hour · The Lanterns',
      'activity': {
        'kind': 'listening',
        'app': 'ListenBrainz',
        'title': 'Blue Hour',
        'artist': 'The Lanterns',
        'album': 'Evenings',
      },
    });
    await settle(tester);
    // the round picture by their message
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => w is CorePicture && w.size == 30 && w.name == 'Leo',
          )
          .hitTestable()
          .first,
    );
    await settle(tester);
    expect(find.text('Message'), findsOneWidget);
    expect(find.text('Blue Hour'), findsOneWidget);
    expect(find.text('2 mutual groups'), findsOneWidget);
    expect(find.text('Not confirmed'), findsOneWidget);
    await shot(tester, 'h-person');
    // compared pictures with him meanwhile
    await tester.tap(find.text('Confirm'));
    await settle(tester);
    expect(find.text('Waiting for @leo:x.org'), findsOneWidget);
    a.sure = const CoreTrust(confirmed: true);
    a.confirm
      ..step = CoreConfirmStep.done
      ..heard.add(null);
    await settle(tester);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Confirmed'), findsOneWidget);
    await tester.tap(find.text('Block'));
    await settle(tester);
    await tester.tap(find.text('Block').last);
    await settle(tester);
    expect(a.bad, {_leo});
    expect(find.text('Unblock'), findsOneWidget);
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(find.text('Unblock'), findsNothing);

    // a living portrait makes the page black
    a.statuses.all[_leo] = CoreStatus({
      'emoji': '🌿',
      'text': 'On a walk',
      'portrait': {'on': true},
    });
    unawaited(
      CorePersonPane.show(
        tester.element(find.byType(CoreChatPage)),
        a,
        const CorePerson(id: _leo, name: 'Leo', picture: 'mxc://x/leo'),
        chat: '!c',
      ),
    );
    await settle(tester);
    await settle(tester);
    expect(find.byType(VibeLivingPortrait), findsOneWidget);
    expect(find.text('🌿 On a walk'), findsOneWidget);
    await shot(tester, 'i-portrait');
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hold, react, send, view a photo', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    await tester.longPress(words('The hills then'));
    await settle(tester);
    await shot(tester, '8-hold');
    expect(find.text('Copy'), findsOneWidget);
    await tester.tap(find.byWidgetPredicate(
        (w) => w is VibeAnimatedEmoji && w.emoji == '😂',
      ));
    await settle(tester);
    expect(a.chat.done, contains('react z1 😂'));
    expect(find.text('Copy'), findsNothing);

    // slide from the held message onto a card and let go
    final g = await tester.startGesture(
      tester.getCenter(words('The hills then')),
    );
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final pin = tester.getCenter(find.text('Pin'));
    await g.moveBy(const Offset(-2, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await g.moveTo(pin);
    await tester.pump(const Duration(milliseconds: 100));
    await g.up();
    await settle(tester);
    expect(a.chat.done, contains('pin z1 true'));

    await tester.longPress(words('The hills then'));
    await settle(tester);
    await tester.tap(find.text('More'));
    await settle(tester);
    expect(find.text('Seen by'), findsOneWidget);
    await tester.tapAt(const Offset(200, 60));
    await settle(tester);

    await tester.enterText(find.byType(TextField), ' See you ');
    await tester.tap(find.bySemanticsLabel('Send'));
    await settle(tester);
    expect(a.chat.done, contains('send See you'));

    // swiping left answers it
    await tester.drag(words('The hills then'), const Offset(-160, 0));
    await settle(tester);
    await shot(tester, 'a-reply');
    expect(find.text('Replying to yourself'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Great');
    await tester.tap(find.bySemanticsLabel('Send'));
    await settle(tester);
    expect(a.chat.done, contains('reply z1 Great'));
    expect(find.text('Replying to yourself'), findsNothing);

    // a mention is offered while typing, and reaches the person
    await tester.enterText(find.byType(TextField), 'Hi @mi');
    await settle(tester);
    await shot(tester, 'd-mention');
    await tester.tap(find.text('Mia').last);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Send'));
    await settle(tester);
    expect(a.chat.done, contains('send Hi @Mia to $_mia'));
    expect(a.room.wrote, contains(true));

    // changing a message: its words are there, and go back when it's done
    await tester.enterText(find.byType(TextField), 'half a thought');
    await tester.longPress(words('The hills then'));
    await settle(tester);
    await tester.tap(find.text('Edit'));
    await settle(tester);
    await shot(tester, 'e-edit');
    expect(find.text('Editing message'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'The hills, then');
    await tester.tap(find.bySemanticsLabel('Save'));
    await settle(tester);
    expect(a.chat.done, contains('edit z1 The hills, then'));
    expect(find.text('half a thought'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await settle(tester);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 1600));
    await settle(tester);
    await tester.tap(find.text('3/3').evaluate().isEmpty
        ? find.text('1/3')
        : find.text('3/3'));
    await settle(tester);
    await shot(tester, '9-viewer');
    expect(find.byType(CoreViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.byType(CoreViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('once, hidden, quantum-safe and links', (tester) async {
    final a = await chat(
      tester,
      all: [
        _m('l', _leo, text: 'Look https://keepr.example/walks', at: 1),
        _m('s1', _mia, text: 'Opened words', sealed: true, at: 20),
        _m('s2', _mia, text: 'Placeholder', sealed: false, at: 21),
        _m(
          'h',
          _leo,
          kind: CoreKind.photo,
          media: _photo('h'),
          hidden: true,
          at: 40,
        ),
        _m(
          'o',
          _mia,
          kind: CoreKind.once,
          secret: _m('o', _mia, text: 'Only once'),
          at: 60,
        ),
      ],
    );
    a.room.encrypted = false;
    a.room.heard.add(null);
    await settle(tester);
    await settle(tester);
    await shot(tester, 'b-special');
    expect(find.text('Sunday walks nearby'), findsOneWidget);
    expect(words('keepr.example/walks'), findsNothing);
    expect(words('Opened words'), findsOneWidget);
    expect(words('Placeholder'), findsNothing);
    expect(words('Only once'), findsNothing);

    // the first tap only uncovers it
    await tester.tap(find.text('Tap to see'));
    await settle(tester);
    expect(find.byType(CoreViewer), findsNothing);
    expect(find.text('Tap to see'), findsNothing);

    await tester.tap(find.text('Message · tap to view once'));
    await settle(tester);
    expect(words('Only once'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    for (var i = 0; i < 3; i++) {
      await settle(tester);
    }
    expect(a.chat.done, contains('viewed o'));
    expect(find.text('Message · tap to view once'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('effects, a check-in, parts, later and messages that go', (
    tester,
  ) async {
    final now = DateTime.now();
    final a = await chat(
      tester,
      all: [
        _m('e1', _leo, text: 'We won', extra: const {
          'chat.keepr.effect': 'party',
        }),
        _m('e2', _mia, text: 'Check-in: on my way', at: 40, extra: {
          'chat.keepr.checkin': {
            'kind': 'timer',
            'state': 'on',
            'until': now.millisecondsSinceEpoch + 3600000,
          },
        }),
        _m(
          'e3',
          _me,
          kind: CoreKind.file,
          text: 'film.mp4.part2of2',
          at: 80,
          media: CoreMedia(name: 'film.mp4.part2of2', source: _Source('b')),
          extra: const {
            'chat.keepr.chunk': {
              'v': 1,
              'id': 'x',
              'index': 1,
              'total': 2,
              'name': 'film.mp4',
              'mimetype': 'video/mp4',
              'size': 12000000,
              'parts': ['e0'],
            },
          },
        ),
        _m('e4', _leo, text: 'Gone soon', time: now),
        _m(
          'e5',
          _leo,
          text: 'Long gone',
          time: now.subtract(const Duration(minutes: 90)),
        ),
      ],
    );
    a.room.set['chat.keepr.disappearing'] = [
      (
        key: '',
        sender: _me,
        content: {
          'seconds': 3600,
          'since': now
              .subtract(const Duration(hours: 5))
              .millisecondsSinceEpoch,
        },
      ),
    ];
    a.room.heard.add(null);
    await settle(tester);
    await settle(tester);
    await shot(tester, 'd-own');
    expect(find.byTooltip('Party effect'), findsOneWidget);
    expect(find.text('Check-in'), findsOneWidget);
    expect(find.text('film.mp4'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(words('Gone soon'), findsOneWidget);
    expect(words('Long gone'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Tomorrow');
    await settle(tester);
    await tester.longPress(find.byIcon(KeeprIcons.send));
    await settle(tester);
    await shot(tester, 'e-options');
    expect(find.text('Send with effect'), findsOneWidget);
    await tester.tap(find.text('Send later'));
    await settle(tester);
    await settle(tester);
    await tester.tap(find.text('In 1 hour'));
    await settle(tester);
    await settle(tester);
    expect(a.chat.done, isNot(contains('send Tomorrow')));
    expect(find.text('Tomorrow'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);

    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    await settle(tester);
    await shot(tester, 'f-more');
    expect(find.text('Disappearing messages'), findsOneWidget);
    expect(find.text('1 hour'), findsOneWidget);
    await tester.tap(find.text('Scheduled messages'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bujji sits above the text box and answers', (tester) async {
    const sensors = 'dev.fluttercommunity.plus/sensors';
    tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel('$sensors/method'),
        (_) async => null,
      )
      ..setMockStreamHandler(
        const EventChannel('$sensors/user_accel'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    await VibeBuddy.set(on: true);
    addTearDown(() => VibeBuddy.set(on: false));
    final a = await chat(tester);
    await settle(tester);
    // what it plans for later goes by
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await shot(tester, 'g-bujji');
    expect(find.byType(VibeBuddyFace), findsOneWidget);
    final row = tester.getRect(find.byType(VibeBuddyFace));
    expect(
      tester.getRect(words('The hills then')).bottom,
      lessThan(row.bottom),
    );
    // asked something: it answers here and nothing is sent
    await tester.enterText(find.byType(TextField), '@bujji what can you do');
    await settle(tester);
    await tester.tap(find.byIcon(KeeprIcons.send));
    await settle(tester);
    await settle(tester);
    expect(a.chat.done.where((d) => d.startsWith('send')), isEmpty);
    expect(find.text('@bujji what can you do'), findsNothing);
    // a message brings no trouble, and closing it leaves nothing behind
    a.said.add(
      CoreNews(
        chat: '!c',
        id: 'zz',
        kind: CoreNewsKind.message,
        type: 'm.room.message',
        sender: _leo,
        mine: false,
        time: DateTime.now(),
        content: const {'msgtype': 'm.text', 'body': 'good morning'},
      ),
    );
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the samurai cuts what others delete', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    expect(words('Sunday works for me'), findsOneWidget);
    a.chat
      ..all = [
        for (final m in a.chat.all)
          m.id == 'c1' ? _m('c1', _mia, kind: CoreKind.deleted, at: 40) : m,
      ]
      ..heard.add(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // still whole while he's on his way
    expect(find.text('Deleted by Mia'), findsOneWidget);
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Deleted by Mia'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('search', (tester) async {
    await chat(tester);
    await settle(tester);
    await tester.tap(find.byTooltip('Search'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'sunday');
    await settle(tester);
    await settle(tester);
    await shot(tester, 'c-search');
    expect(find.text('1 of 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Older'));
    await settle(tester);
    expect(find.text('2 of 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Close search'));
    await settle(tester);
    expect(find.text('Sunday walk'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pack emoji by name, and a double tap', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'so :lea');
    await settle(tester);
    await shot(tester, 'e1-names');
    await tester.tap(find.text('leaf'));
    await settle(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      'so :leaf: ',
    );
    await tester.enterText(find.byType(TextField).last, '');
    expect(a.opened, isNotEmpty);

    await AppSettings.doubleTapToReact.setItem(true);
    await AppSettings.doubleTapAction.setItem('star');
    CoreChatSettingsPage.changed.value++;
    await settle(tester);
    final m = _some().lastWhere(
      (m) => m.words.kind == CoreKind.text && m.words.text.length > 3,
    );
    final at = find.textContaining(m.words.text, findRichText: true).last;
    await settle(tester);
    await tester.tap(at);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(at);
    await settle(tester);
    expect(VibeStarred.isStarred('!c', m.id!), isTrue);
    await VibeStarred.toggle('!c', m.id!);
    await AppSettings.doubleTapAction.setItem('react');
    await AppSettings.doubleTapToReact.setItem(false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('what was shared', (tester) async {
    CoreMedia thing(String name) =>
        CoreMedia(name: name, size: 204800, source: _Source(name));
    final a = await chat(
      tester,
      all: [
        ..._some(),
        _m(
          'f1',
          _leo,
          kind: CoreKind.file,
          media: thing('Map of the lake.pdf'),
          at: 50,
        ),
        _m('l1', _mia, text: 'See https://keepr.example/walks.', at: 51),
        _m(
          'h1',
          _mia,
          kind: CoreKind.photo,
          media: _photo('h1'),
          hidden: true,
          at: 52,
        ),
      ],
    );
    await VibeStarred.toggle('!c', 'gone');
    await VibeStarred.toggle('!c', 'a1');
    await settle(tester);
    Future<void> open(String what) async {
      await tester.tap(find.byTooltip('More'));
      await settle(tester);
      await tester.tap(find.text('Shared'));
      await settle(tester);
      if (what == 'Media') await shot(tester, 's0-pick');
      await tester.tap(find.text(what).last);
      await settle(tester);
      await shot(tester, 's-${what.split(' ').first.toLowerCase()}');
      expect(tester.takeException(), isNull);
    }

    Future<void> shut() async {
      await tester.tapAt(const Offset(200, 20));
      await settle(tester);
    }

    await open('Media');
    expect(a.opened, contains('media'));
    // the covered one stays out
    expect(find.bySemanticsLabel('Photo').evaluate().length, greaterThan(2));
    await shut();
    await open('Files');
    expect(find.text('Map of the lake.pdf'), findsWidgets);
    await shut();
    await open('Links');
    expect(find.text('https://keepr.example/walks'), findsOneWidget);
    await shut();
    await open('Voice messages');
    await shut();
    await open('Starred');
    expect(find.text('Bring boots'), findsOneWidget);
    expect(find.text('Message not available'), findsOneWidget);
    await tester.tap(find.byTooltip('Unstar').last);
    await settle(tester);
    expect(VibeStarred.ids('!c'), ['a1']);
    // it shows in the chat
    await tester.tap(find.text('Bring boots'));
    await settle(tester);
    expect(find.text('Bring boots'), findsNothing);
    final wrong = tester.takeException();
    expect(wrong, isNull, reason: '${wrong is Error ? wrong.stackTrace : ''}');
  });

  testWidgets('a group: its members, permissions and privacy', (tester) async {
    final a = await chat(tester);
    await settle(tester);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    await shot(tester, 'g1-menu');
    await tester.tap(find.text('Group'));
    await settle(tester);
    await shot(tester, 'g2-group');
    expect(find.text('Permissions'), findsOneWidget);

    await tester.tap(find.text('Members').last);
    await settle(tester);
    await shot(tester, 'g3-members');
    expect(find.text('Moderator'), findsOneWidget);
    expect(find.text('Invited'), findsWidgets);
    // nothing can be done with yourself
    expect(find.byTooltip('More'), findsWidgets);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey(_leo)),
        matching: find.byTooltip('More'),
      ),
    );
    await settle(tester);
    await shot(tester, 'g4-one');
    expect(find.text('Make moderator'), findsNothing);
    await tester.tap(find.text('Make member'));
    await settle(tester);
    expect(a.rights['users'], {_me: 100});
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey(_leo)),
        matching: find.byTooltip('More'),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Ban'));
    await settle(tester);
    await tester.tap(find.text('Ban').last);
    await settle(tester);
    expect(a.acts, ['ban $_leo']);
    await tester.tapAt(const Offset(200, 20));
    await settle(tester);

    await tester.tap(find.text('Permissions'));
    await settle(tester);
    await shot(tester, 'g5-permissions');
    await tester.tap(find.text('Invite people'));
    await settle(tester);
    await tester.tap(find.text('Admins').last);
    await settle(tester);
    expect(a.rights['invite'], 100);
    expect(a.rights['users'], {_me: 100});
    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);

    await tester.tap(find.text('Privacy'));
    await settle(tester);
    await tester.tap(find.text('Public: anyone can join'));
    await settle(tester);
    await shot(tester, 'g6-privacy');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(a.acts.last, 'public sunday-walk');
    expect(tester.takeException(), isNull);
  });

  test('writing: formatting and mentions', () {
    const people = [
      CorePerson(id: _leo, name: 'Leo'),
      CorePerson(id: _mia, name: 'Mia Bee'),
      CorePerson(id: '@leo:y.org', name: 'Same'),
      CorePerson(id: '@lea:y.org', name: 'Same'),
    ];
    expect(CoreWrite.read('plain & simple <b>', people).html, isNull);
    expect(CoreWrite.read('two\nlines', people).html, isNull);
    expect(
      CoreWrite.read('so **bold**', people).html,
      contains('<strong>bold</strong>'),
    );
    expect(CoreWrite.mention(people[1], people), '@[Mia Bee]');
    // two with one name can only be told apart by their ids
    expect(CoreWrite.mention(people[2], people), '@leo:y.org');
    final both = CoreWrite.read('@Leo and @[Mia Bee] and @nobody', people);
    expect(both.people, [_leo, _mia]);
    expect(both.html, contains('matrix.to/#/$_mia'));
    expect(CoreWrite.read('@leo:y.org hi', people).people, ['@leo:y.org']);
    expect(CoreWrite.read('@room look', people).room, isTrue);
    expect(CoreWrite.read('mail@room', people).room, isFalse);
    // emoji from packs, by name; not in code
    const packs = {'cat_1': 'mxc://x.org/cat'};
    final cat = CoreWrite.read('look :cat_1: :dog:', people, emoji: packs);
    expect(cat.html, contains('src="mxc://x.org/cat"'));
    expect(cat.html, contains('data-mx-emoticon'));
    expect(cat.html, contains(':dog:'));
    expect(CoreWrite.read('`:cat_1:`', people, emoji: packs).html,
        isNot(contains('mxc:')));
    expect(CoreWrite.read('at 10:30:15', people, emoji: packs).html, isNull);
  });

  test('links to people and chats, and nothing else', () {
    expect(coreLinkTo('https://matrix.to/#/@ann:x.org')?.id, '@ann:x.org');
    expect(coreLinkTo('https://evil.example/#/@ann:x.org'), isNull);
    expect(coreLinkTo('https://example.org/page'), isNull);
    expect(coreOnlyEmoji('👍 🎉'), isTrue);
    expect(coreOnlyEmoji('ok 👍'), isFalse);
    expect(coreOnlyEmoji('123'), isFalse);
  });
}
