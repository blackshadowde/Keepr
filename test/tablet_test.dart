// SPDX-License-Identifier: AGPL-3.0-or-later

// Tablets: the list, the chat and its details side by side. With KEEPR_SHOTS
// set to a folder it also saves pictures.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'classic_look.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/vibe_classic_home.dart';
import 'package:vibe/vibe/vibe_dm_pane.dart';
import 'package:vibe/vibe/vibe_home_filters.dart';
import 'package:vibe/vibe/vibe_style_page.dart';
import 'package:vibe/widgets/theme_builder.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/vibe/vibe_baked_photo.dart';
import 'package:vibe/vibe/vibe_bubble_pick.dart';
import 'package:vibe/vibe/vibe_connection.dart';
import 'package:vibe/vibe/vibe_dm_detail.dart';
import 'package:vibe/vibe/vibe_set_status.dart';
import 'package:vibe/vibe/vibe_message.dart';
import 'package:vibe/vibe/vibe_panes.dart';
import 'package:vibe/vibe/vibe_slash.dart';
import 'package:vibe/widgets/matrix.dart';

import 'utils/test_client.dart';

void main() {
  final shots = Platform.environment['KEEPR_SHOTS'];

  late Client client;
  late SharedPreferences store;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    store = await SharedPreferences.getInstance();
    await AppSettings.vibeBootIntro.setItem(false);
    final base = await prepareTestClient();
    client = _Me(base.database);
    // it checks the connection on its own timer
    VibeConnWatch.of(client);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
          'dev.flutter.pigeon.wakelock_plus_platform_interface'
          '.WakelockPlusApi.toggle',
          (_) async =>
              const StandardMessageCodec().encodeMessage(<Object?>[null]),
        );
    // the wallpaper's drift asks for the sensors
    const sensors = 'dev.fluttercommunity.plus/sensors';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel('$sensors/method'),
        (_) async => null,
      )
      ..setMockStreamHandler(
        const EventChannel('$sensors/user_accel'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    for (final (family, files) in [
      (
        'LexendDeca',
        [
          for (final f in Directory('assets/fonts').listSync())
            if (f.path.contains('LexendDeca') && f.path.endsWith('.ttf'))
              f.path,
        ],
      ),
      ('MaterialIcons', [?Platform.environment['KEEPR_ICONS']]),
      ('KeeprIcons', ['assets/fonts/KeeprIcons.ttf']),
    ]) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(
          File(f).readAsBytes().then((b) => ByteData.sublistView(b)),
        );
      }
      await loader.load();
    }
  });

  Widget app(Widget home, {ColorScheme? colours}) => RepaintBoundary(
    key: const Key('all'),
    child: Provider<MatrixState>.value(
      value: _State(client, store),
      child: ThemeBuilder(builder: (_, _, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        theme: ThemeData(
          fontFamily: 'LexendDeca',
          colorScheme: colours ?? ColorScheme.fromSeed(
            seedColor: const Color(0xFF7A5CC0),
            brightness: Brightness.dark,
          ),
        ),
        home: home,
      )),
    ),
  );

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('all')),
      );
      final image = await box.toImage(pixelRatio: .7);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  final list = Material(
    type: MaterialType.transparency,
    child: ListView(
      children: [
        for (final n in ['Gowtham', 'Design', 'Amma'])
          ListTile(title: Text(n), leading: const CircleAvatar()),
      ],
    ),
  );

  testWidgets('a chat beside the list, with its details', (tester) async {
    tester.view.physicalSize = const Size(1400, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final room = Room(
      id: RoomId('!r:x.org'),
      client: client,
      membership: Membership.join,
    );
    var n = 0;
    final start = DateTime(2026, 12, 26, 20, 5);
    Event make(bool mine, String words) => Event(
      type: EventTypes.Message,
      eventId: EventId('\$e${n++}'),
      senderId: UserId(mine ? '@me:x.org' : '@gow:x.org'),
      originServerTs: start.add(Duration(minutes: n)),
      status: EventStatus.synced,
      room: room,
      content: {'msgtype': MessageTypes.Text, 'body': words},
    );
    final events = [
      make(true, 'Did you reach?'),
      make(false, 'Yes, an hour ago. The road was empty all the way up.'),
      make(false, 'Going for a walk now, will call you from the top'),
      make(
        true,
        'Take the path on the left, it is longer but you can see the whole '
        'valley from there, and there is a small tea shop at the end of it.',
      ),
    ].reversed.toList();
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: events));
    await tester.pumpWidget(
      app(
        Scaffold(
          body: VibePanes(
            list: list,
            page: ChatPage(roomId: '!r:x.org', timeline: timeline),
          ),
        ),
      ),
    );
    await settle(tester);
    final problems = <Object?>[tester.takeException()];
    await shot(tester, 'chatt-1');
    final chat = tester.state<ChatController>(find.byType(ChatPageWithRoom));
    expect(VibeThemes.isThreeColumnMode(chat.context), isTrue);
    // AnimatedSize marks itself again in its last step while the pane's width
    // moves; only the debug check minds
    final was = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!'${d.exception}'.contains('RenderAnimatedSize')) was?.call(d);
    };
    chat.openDetails();
    await settle(tester);
    FlutterError.onError = was;
    problems.add(tester.takeException());
    await shot(tester, 'chatt-2');
    expect(tester.getSize(find.byType(VibeDmDetail)).width, VibePanes.side);
    chat.openDetails();
    await settle(tester);
    expect(find.byType(VibeDmDetail), findsNothing);

    // held upright: the details slide over the chat
    tester.view.physicalSize = const Size(920, 1400);
    await settle(tester);
    chat.openDetails();
    await settle(tester);
    problems.add(tester.takeException());
    await shot(tester, 'chatt-3');
    expect(find.byType(VibeDmDetail), findsOneWidget);
    expect(problems, everyElement(isNull));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('a person, and the look of messages', (tester) async {
    tester.view.physicalSize = const Size(1400, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final room = Room(
      id: RoomId('!p:x.org'),
      client: client,
      membership: Membership.join,
    );
    await tester.pumpWidget(
      app(
        Scaffold(
          body: VibePanes(
            list: list,
            page: VibeDmDetail(room: room, onBack: () {}, onOpenChat: () {}),
          ),
        ),
      ),
    );
    await settle(tester);
    final problem = tester.takeException();
    await shot(tester, 'chatt-5');
    await tester.pumpWidget(
      app(
        Scaffold(
          body: VibePanes(
            list: list,
            page: VibeSetStatusPage(client: client, beside: true),
          ),
        ),
      ),
    );
    await settle(tester);
    final other = tester.takeException();
    await shot(tester, 'chatt-6');
    expect([problem, other], everyElement(isNull));
    await tester.pumpWidget(
      app(
        const Scaffold(
          body: Center(child: SizedBox(width: 412, height: 190, child: VibeBubblePick())),
        ),
      ),
    );
    await settle(tester);
    await shot(tester, 'chatt-7');
    await tester.tap(find.text('Separate'));
    await settle(tester);
    expect(AppSettings.vibeBubbles.value, isTrue);
    await tester.tap(find.text('One card'));
    await settle(tester);
    expect(AppSettings.vibeBubbles.value, isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  for (final b in Brightness.values) {
    testWidgets('classic in the normal app, ${b.name}', (tester) async {
      await classicLook(true);
      addTearDown(() => classicLook(false));
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final colours = classicColours(b);
      final start = DateTime(2026, 12, 26, 20, 5);
      Room room(String id, String name, {int fresh = 0}) {
        final r = Room(
          id: RoomId(id),
          client: client,
          membership: Membership.join,
          notificationCount: fresh,
        );
        r.setState(
          Event(
            type: EventTypes.RoomName,
            eventId: EventId('\$n$id'),
            senderId: UserId('@gow:x.org'),
            originServerTs: start,
            stateKey: '',
            room: r,
            content: {'name': name},
          ),
        );
        return r;
      }

      await tester.pumpWidget(
        app(
          colours: colours,
          Scaffold(
            body: Column(
              children: [
                VibePlainTitle(
                  words: 'Chats',
                  picture: const CircleAvatar(),
                  onMe: () {},
                  onSearch: () {},
                  onAdd: () {},
                  onHold: () {},
                ),
                VibePlainTabs(
                  filter: VibeHomeFilter.all,
                  fresh: 1,
                  onPick: (_) {},
                ),
                Expanded(
                  child: VibeDmPane(
                    rooms: [
                      room('!a:x.org', 'Gowtham', fresh: 2),
                      room('!b:x.org', 'Design'),
                      room('!c:x.org', 'Amma'),
                    ],
                    activeRoomId: null,
                    showSearch: false,
                    onOpen: (_) {},
                    onTap: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await settle(tester);
      final problems = <Object?>[tester.takeException()];
      await shot(tester, 'chatn-1-${b.name}');
      expect(find.text('Gowtham'), findsOneWidget);
      expect(find.text('Reply…'), findsNothing);

      final r = room('!n:x.org', 'Gowtham');
      var n = 0;
      Event make(bool mine, String words, [String? to]) => Event(
        type: EventTypes.Message,
        eventId: EventId('\$n${n++}'),
        senderId: UserId(mine ? '@me:x.org' : '@gow:x.org'),
        originServerTs: start.add(Duration(minutes: n)),
        status: EventStatus.synced,
        room: r,
        content: {
          'msgtype': MessageTypes.Text,
          'body': words,
          if (to != null)
            'm.relates_to': {
              'm.in_reply_to': {'event_id': to},
            },
        },
      );
      final events = [
        make(true, 'Did you reach?'),
        make(false, 'Yes, an hour ago. The road was empty all the way up.'),
        make(false, 'Going for a walk now', r'$n0'),
        make(true, 'Take the path on the left: https://x.org', r'$n1'),
      ].reversed.toList();
      await tester.pumpWidget(
        app(
          colours: colours,
          ChatPage(
            roomId: '!n:x.org',
            timeline: Timeline(room: r, chunk: TimelineChunk(events: events)),
          ),
        ),
      );
      await settle(tester);
      problems.add(tester.takeException());
      await shot(tester, 'chatn-2-${b.name}');

      await tester.pumpWidget(app(colours: colours, const VibeStylePage()));
      await settle(tester);
      problems.add(tester.takeException());
      await shot(tester, 'chatn-3-${b.name}');
      expect(find.text('Classic'), findsOneWidget);
      expect(find.text('Expressive'), findsOneWidget);
      expect(find.text('Your colour'), findsOneWidget);
      expect(find.text('Coloured messages'), findsOneWidget);
      // back to what it was, from the page itself
      await tester.tap(find.text('Expressive'));
      await settle(tester);
      expect(VibeClassic.on, isFalse);
      await tester.tap(find.text('Classic'));
      await settle(tester);
      expect(VibeClassic.on, isTrue);
      problems.add(tester.takeException());
      expect(problems, everyElement(isNull));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  }

  testWidgets('a message on its way out closes the card round it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => VibeSlash.active.value = {});
    final room = Room(
      id: RoomId('!d:x.org'),
      client: client,
      membership: Membership.join,
    );
    final start = DateTime(2026, 12, 26, 20, 5);
    final events = [
      for (var i = 0; i < 3; i++)
        Event(
          type: EventTypes.Message,
          eventId: EventId('\$d$i'),
          senderId: UserId('@me:x.org'),
          originServerTs: start.add(Duration(minutes: i)),
          status: EventStatus.synced,
          room: room,
          content: {'msgtype': MessageTypes.Text, 'body': 'Message $i'},
        ),
    ].reversed.toList();
    await tester.pumpWidget(
      app(
        ChatPage(
          roomId: '!d:x.org',
          timeline: Timeline(room: room, chunk: TimelineChunk(events: events)),
        ),
      ),
    );
    await settle(tester);
    Iterable<VibeBubblePainter> cards() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p) => p.painter)
        .whereType<VibeBubblePainter>();
    expect(cards().where((p) => p.farTop == 0).length, 2);
    VibeSlash.active.value = {r'$d1'};
    await tester.pump();
    expect(cards().where((p) => p.farTop == 0), isEmpty);
    // picking one message for the menu shows no selection bar
    final chat = tester.state<ChatController>(find.byType(ChatPageWithRoom));
    chat.withOne(events.first, () {
      expect(chat.selectedEvents, hasLength(1));
      expect(chat.selectMode, isFalse);
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('no chat open', (tester) async {
    tester.view.physicalSize = const Size(1400, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(Scaffold(body: VibePanes(list: list, page: const VibeNoChat()))),
    );
    await settle(tester);
    await shot(tester, 'chatt-4');
    final before = VibeNoChat.start.value;
    await tester.tap(find.text('New chat'));
    expect(VibeNoChat.start.value, before + 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the photo behind a chat is worked out once', (tester) async {
    late Uint8List png;
    await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(
        const Rect.fromLTWH(0, 0, 80, 40),
        Paint()..color = const Color(0xFF3366AA),
      );
      final img = await rec.endRecording().toImage(80, 40);
      png = (await img.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    });
    var loads = 0;
    Widget photo() => app(
      Center(
        child: SizedBox(
          width: 300,
          height: 200,
          child: VibeBakedPhoto(
            id: 'a',
            load: () async {
              loads++;
              return png;
            },
            blur: 3,
            opacity: .5,
            tint: const Color(0x247A5CC0),
          ),
        ),
      ),
    );
    await tester.pumpWidget(photo());
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
    final state = tester.state<VibeBakedPhotoState>(
      find.byType(VibeBakedPhoto),
    );
    expect(state.image?.width, 300);
    expect(state.image?.height, 200);
    final had = state.image;
    await tester.pumpWidget(photo());
    await tester.pump(const Duration(seconds: 1));
    expect(identical(state.image, had), isTrue);
    expect(loads, 1);
  });
}

class _Me extends Client {
  _Me(DatabaseApi store) : super('Keepr tablet test', database: store);
  @override
  UserId? get userID => UserId('@me:x.org');
}

class _State extends Fake implements MatrixState {
  @override
  final Client client;
  @override
  final SharedPreferences store;
  _State(this.client, this.store);
  @override
  bool get isMultiAccount => false;
  @override
  bool get hasComplexBundles => false;
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => 'state';
}
