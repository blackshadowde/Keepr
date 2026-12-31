// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_calls.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/call/core_call_page.dart';
import 'package:vibe/vibe/call/core_line.dart';
import 'package:vibe/vibe/call/core_talk.dart';

CoreCallSeat _seat(String who) => CoreCallSeat(
  person: '@$who:x',
  device: 'D',
  until: DateTime.now().add(const Duration(hours: 1)),
  places: const ['https://theirs.x'],
);

class _Calls extends Fake implements CoreCalls {
  List<CoreCallSeat> now;
  List<String> mineAre;
  _Calls(this.now, {this.mineAre = const ['https://mine.x']});
  final done = <String>[];
  final seen = StreamController<List<CoreCallSeat>>.broadcast();
  final heard = StreamController<CoreCallKey>.broadcast();
  Object? refuses;
  Completer<void>? sitting;
  @override
  String get here => '@me:x:D';
  @override
  Stream<CoreCallKey> get keys => heard.stream;
  @override
  bool mine(CoreCallSeat s) => s.id == here;
  @override
  Future<List<CoreCallSeat>> seats(String chat) async => now;
  @override
  Stream<List<CoreCallSeat>> watch(String chat) => seen.stream;
  @override
  Future<List<String>> places() async => mineAre;
  @override
  Future<({String url, String pass})> pass(
    String chat,
    List<String> places,
  ) async {
    if (refuses != null) throw refuses!;
    done.add('pass ${places.single}');
    return (url: 'wss://x', pass: 'p');
  }

  @override
  Future<void> sit(
    String chat, {
    required List<String> places,
    required bool video,
  }) async {
    done.add('sit ${places.single}');
    await sitting?.future;
  }

  @override
  Future<void> leave(String chat) async => done.add('leave');
  @override
  Future<void> ring(String chat, {String? person}) async =>
      done.add('ring $person');
  @override
  Future<void> share(
    String chat,
    Uint8List key,
    int index,
    List<CoreCallSeat> to,
  ) async => done.add('share $index ${[for (final s in to) s.person]}');
}

class _Line extends CoreLine {
  final done = <String>[];
  @override
  final others = <String, CoreVoice>{};
  @override
  CoreVoice? me;
  @override
  bool mending = false, lost = false, mic = true, camera = false, loud = false;
  void change(void Function() f) {
    f();
    notifyListeners();
  }

  @override
  Future<void> open({required bool group}) async => done.add('open');
  @override
  Future<void> key(
    Uint8List key,
    int index,
    String seat, {
    bool own = false,
  }) async => done.add('key $index $seat');
  @override
  Future<void> connect(
    String url,
    String pass, {
    required bool camera,
  }) async {
    done.add('connect $url');
    this.camera = camera;
    me = CoreVoice(seat: '@me:x:D', camera: camera ? Colors.teal : null);
  }

  @override
  Future<void> setMic(bool on) async => change(() => mic = on);
  @override
  Future<void> setCamera(bool on) async => change(() => camera = on);
  @override
  Future<void> setLoud(bool on) async => change(() => loud = on);
  @override
  Future<void> flip() async => done.add('flip');
  @override
  Widget view(Object picture, {bool whole = false}) =>
      ColoredBox(color: picture as Color);
  @override
  Future<void> close() async => done.add('close');
}

class _Account extends Fake implements CoreAccount {
  @override
  String get id => '@me:x';
  @override
  Future<List<CorePerson>> members(String chatId) async => const [
    CorePerson(id: '@leo:x', name: 'Leo'),
    CorePerson(id: '@mia:x', name: 'Mia'),
    CorePerson(id: '@ana:x', name: 'Ana'),
    CorePerson(id: '@me:x', name: 'Me'),
  ];
  @override
  Future<Uint8List> picture(String url, int size) async => throw 'none';
}

const _direct = CoreChat(
  id: '!c',
  name: 'Leo',
  members: 2,
  direct: true,
  person: '@leo:x',
);
const _group = CoreChat(id: '!g', name: 'Sunday walk', members: 4);

void main() {
  (CoreTalk, _Calls, _Line, List<String?>) make({
    List<CoreCallSeat> now = const [],
    CoreChat chat = _direct,
    bool video = false,
    List<String> places = const ['https://mine.x'],
  }) {
    final calls = _Calls(now, mineAre: places);
    final line = _Line();
    final sounds = <String?>[];
    return (
      CoreTalk(
        calls: calls,
        chat: chat,
        video: video,
        line: line,
        sound: sounds.add,
      ),
      calls,
      line,
      sounds,
    );
  }

  test('calling someone: it rings, they come, they hang up', () {
    fakeAsync((time) {
      final (talk, calls, line, sounds) = make();
      unawaited(talk.start());
      time.flushMicrotasks();
      expect(talk.step, CoreTalkStep.waiting);
      expect(calls.done, [
        'pass https://mine.x',
        'sit https://mine.x',
        'ring @leo:x',
      ]);
      // your key is in use before anything is sent
      expect(line.done, ['open', 'key 0 @me:x:D', 'connect wss://x']);
      expect(sounds, ['wait']);
      // Leo sits down: he gets the key; his comes
      calls.seen.add([_seat('leo')]);
      calls.heard.add(
        CoreCallKey(
          chat: '!c',
          person: '@leo:x',
          device: 'D',
          index: 3,
          key: Uint8List(16),
        ),
      );
      time.flushMicrotasks();
      expect(calls.done.last, 'share 0 [@leo:x]');
      expect(line.done.last, 'key 3 @leo:x:D');
      line.change(
        () => line.others['@leo:x:D'] = const CoreVoice(seat: '@leo:x:D'),
      );
      expect(talk.step, CoreTalkStep.talking);
      expect(sounds.last, 'join');
      time.elapse(const Duration(minutes: 5));
      expect(talk.step, CoreTalkStep.talking);
      line.change(line.others.clear);
      time.elapse(const Duration(seconds: 7));
      expect(talk.step, CoreTalkStep.over);
      expect(calls.done.last, 'leave');
      expect(line.done.last, 'close');
      talk.dispose();
    });
  });

  test('a short break is not the end', () {
    fakeAsync((time) {
      final (talk, _, line, _) = make(now: [_seat('leo')]);
      unawaited(talk.start());
      time.flushMicrotasks();
      expect(talk.step, CoreTalkStep.talking);
      line.change(
        () => line.others['@leo:x:D'] = const CoreVoice(seat: '@leo:x:D'),
      );
      line.change(line.others.clear);
      time.elapse(const Duration(seconds: 3));
      line.change(
        () => line.others['@leo:x:D'] = const CoreVoice(seat: '@leo:x:D'),
      );
      time.elapse(const Duration(seconds: 30));
      expect(talk.step, CoreTalkStep.talking);
      line.change(() => line.lost = true);
      time.flushMicrotasks();
      expect(talk.problem, isA<CoreCutOff>());
      talk.dispose();
    });
  });

  test('joining goes to the server the others are on', () {
    fakeAsync((time) {
      final (talk, calls, _, _) = make(now: [_seat('leo')]);
      unawaited(talk.start());
      time.flushMicrotasks();
      expect(calls.done, [
        'pass https://theirs.x',
        'sit https://theirs.x',
        'share 0 [@leo:x]',
      ]);
      unawaited(talk.hangUp());
      time.flushMicrotasks();
      expect(calls.done.last, 'leave');
      talk.dispose();
    });
  });

  test('nobody answers, no call server, no way in', () {
    fakeAsync((time) {
      var (talk, calls, line, _) = make();
      unawaited(talk.start());
      time.elapse(CoreTalk.patience + const Duration(seconds: 1));
      expect(talk.problem, isA<CoreNoAnswer>());
      expect(calls.done.last, 'leave');
      talk.dispose();

      (talk, calls, line, _) = make(places: const []);
      unawaited(talk.start());
      time.flushMicrotasks();
      expect(talk.problem, isA<CoreNoCalls>());
      expect(calls.done, isEmpty);
      talk.dispose();

      (talk, calls, line, _) = make();
      calls.refuses = 'no';
      unawaited(talk.start());
      time.flushMicrotasks();
      expect(talk.step, CoreTalkStep.failed);
      // no seat was taken, so none is left behind
      expect(calls.done, isEmpty);
      expect(line.done.last, 'close');
      talk.dispose();
    });
  });

  test('hanging up while the seat is being taken leaves none', () {
    fakeAsync((time) {
      final (talk, calls, line, _) = make();
      calls.sitting = Completer();
      unawaited(talk.start());
      time.flushMicrotasks();
      unawaited(talk.hangUp());
      time.flushMicrotasks();
      calls.sitting!.complete();
      time.flushMicrotasks();
      expect(calls.done.last, 'leave');
      expect(line.done, isNot(contains('connect wss://x')));
      talk.dispose();
    });
  });

  group('the page', () {
    final shots = Platform.environment['KEEPR_SHOTS'];
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await AppSettings.init(loadWebConfigFile: false);
      Future<void> font(String family, String path) async {
        if (!File(path).existsSync()) return;
        final l = FontLoader(family)
          ..addFont(
            Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
          );
        await l.load();
      }

      await font('GoogleSansFlex', 'assets/fonts/GoogleSansFlex-Regular.ttf');
      final icons = Platform.environment['KEEPR_ICONS'];
      if (icons != null) await font('MaterialIcons', icons);
      await font('KeeprIcons', 'assets/fonts/KeeprIcons.ttf');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
            'dev.flutter.pigeon.wakelock_plus_platform_interface'
            '.WakelockPlusApi.toggle',
            (_) async =>
                const StandardMessageCodec().encodeMessage(<Object?>[null]),
          );
    });

    Future<void> page(WidgetTester tester, CoreTalk talk) async {
      tester.view.physicalSize = const Size(1200, 2500);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('all'),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'GoogleSansFlex',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF7A5CC0),
                brightness: Brightness.dark,
              ),
            ),
            routerDelegate: _One(
              CoreCallPage(
                account: _Account(),
                talk: talk,
                onClosed: () {},
              ),
            ),
            routeInformationParser: _None(),
            backButtonDispatcher: RootBackButtonDispatcher(),
          ),
        ),
      );
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 60));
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
        File(
          '$shots/call$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    testWidgets('ringing, talking, small, several people', (tester) async {
      final (talk, calls, line, _) = make();
      await page(tester, talk);
      unawaited(talk.start());
      await settle(tester);
      expect(find.text('Ringing'), findsOneWidget);
      await shot(tester, '1-ringing');
      calls.seen.add([_seat('leo')]);
      line.change(
        () => line.others['@leo:x:D'] = const CoreVoice(
          seat: '@leo:x:D',
          speaking: true,
        ),
      );
      await settle(tester);
      expect(find.text('Ringing'), findsNothing);
      await tester.tap(find.byTooltip('Mute'));
      await settle(tester);
      expect(line.mic, isFalse);
      expect(find.byTooltip('Unmute'), findsOneWidget);
      await shot(tester, '2-voice');
      line.change(() {
        line.camera = true;
        line.me = const CoreVoice(seat: '@me:x:D', camera: Colors.teal);
        line.others['@leo:x:D'] = const CoreVoice(
          seat: '@leo:x:D',
          camera: Colors.indigo,
          mic: false,
        );
      });
      await settle(tester);
      await shot(tester, '3-video');
      // small, and back
      await tester.tap(find.byTooltip('Keep chatting'));
      await settle(tester);
      expect(find.byTooltip('Hang up'), findsNothing);
      await shot(tester, '4-small');
      await tester.tapAt(const Offset(330, 130));
      await settle(tester);
      expect(find.byTooltip('Hang up'), findsOneWidget);
      // two more, one of them not heard yet
      calls.seen.add([_seat('leo'), _seat('mia'), _seat('ana')]);
      line.change(
        () => line.others['@mia:x:D'] = const CoreVoice(
          seat: '@mia:x:D',
          camera: Colors.brown,
        ),
      );
      await settle(tester);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      await shot(tester, '5-several');
      await tester.tap(find.text('Mia'));
      await settle(tester);
      await shot(tester, '6-one-big');
      await tester.tap(find.byTooltip('Hang up'));
      await settle(tester);
      expect(talk.step, CoreTalkStep.over);
      expect(calls.done.last, 'leave');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      talk.dispose();
    });

    testWidgets('what went wrong is said', (tester) async {
      final (talk, _, _, _) = make(chat: _group, places: const []);
      await page(tester, talk);
      unawaited(talk.start());
      await settle(tester);
      expect(find.text("Your server doesn't offer calls"), findsOneWidget);
      expect(find.byTooltip('Try again'), findsOneWidget);
      await shot(tester, '7-failed');
      await tester.pumpWidget(const SizedBox());
      talk.dispose();
    });
  });
}

class _None extends RouteInformationParser<Object> {
  @override
  Future<Object> parseRouteInformation(RouteInformation i) async => 0;
}

class _One extends RouterDelegate<Object> with ChangeNotifier {
  final Widget page;
  _One(this.page);
  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => page),
  );
  @override
  Future<bool> popRoute() async => false;
  @override
  Future<void> setNewRoutePath(Object _) async {}
}
