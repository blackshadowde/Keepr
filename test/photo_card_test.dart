// SPDX-License-Identifier: AGPL-3.0-or-later

// Photos and videos sit in a message card. With KEEPR_SHOTS set to a folder
// it also saves pictures.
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

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/vibe_message.dart';
import 'package:vibe/vibe/vibe_photo_stack.dart';
import 'package:vibe/widgets/matrix.dart';

import 'utils/test_client.dart';

void main() {
  final shots = Platform.environment['KEEPR_SHOTS'];

  late Client client;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    await AppSettings.vibeBootIntro.setItem(false);
    final base = await prepareTestClient();
    client = _Me(base.database);
    for (final (family, files) in [
      (
        'GoogleSansFlex',
        [
          for (final f in Directory('assets/fonts').listSync())
            if (f.path.contains('GoogleSansFlex') && f.path.endsWith('.ttf'))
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

  for (final bubbles in [false, true])
  testWidgets('photos and words, bubbles: $bubbles', (tester) async {
    await AppSettings.vibeBubbles.setItem(bubbles);
    addTearDown(() => AppSettings.vibeBubbles.setItem(false));
    tester.view.physicalSize = const Size(1236, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await AppSettings.vibeLowData.setItem(true);
    addTearDown(() => AppSettings.vibeLowData.setItem(false));
    final room = Room(id: RoomId('!r:x.org'), client: client);
    var n = 0;
    final start = DateTime(2026, 12, 26, 20, 5);
    Event make(
      bool mine,
      Map<String, Object?> content, {
      int gap = 0,
    }) => Event(
      type: EventTypes.Message,
      eventId: EventId('\$e${n++}'),
      senderId: UserId(mine ? '@me:x.org' : '@gow:x.org'),
      originServerTs: start.add(Duration(minutes: n + gap)),
      status: EventStatus.synced,
      room: room,
      content: content,
    );
    Map<String, Object?> media(int w, int h, {String? words, bool film = false}) => {
      'msgtype': film ? MessageTypes.Video : MessageTypes.Image,
      'body': words ?? 'a.jpg',
      'filename': 'a.jpg',
      'url': 'mxc://x.org/a',
      'info': {
        'w': w,
        'h': h,
        'size': 180941,
        'duration': 14000,
        'xyz.amorgan.blurhash': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
      },
    };
    Map<String, Object?> text(String t) => {
      'msgtype': MessageTypes.Text,
      'body': t,
    };
    final old = [
      make(false, text('Everyone free on Saturday?')),
      make(false, text('Thinking of a drive to the hills, leave at 6 and back by night')),
      make(true, text('Count me in')),
      make(true, text('Did you reach?')),
      make(false, text('Avnaaa')),
      make(false, text('Almost there')),
      make(false, text('😂😂')),
      make(false, media(900, 1200)),
      make(true, media(1600, 900, words: 'Same place, last year')),
      make(true, text('Look at the light')),
      make(false, media(1600, 900, film: true)),
      make(false, text('Going up now, will call you from the top')),
      make(false, text('Old')),
    ];
    final pile = [
      for (var i = 0; i < 3; i++) make(false, media(900, 1200), gap: 200),
    ];
    final shown = [...old, ...pile].reversed.toList();
    final timeline = Timeline(
      room: room,
      chunk: TimelineChunk(events: shown),
    );
    VibeCards.stacks(shown, {0, 1, 2});
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('all'),
        child: Provider<MatrixState>.value(
          value: _State(client),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            theme: ThemeData(
              fontFamily: 'GoogleSansFlex',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF7A5CC0),
                brightness: Brightness.dark,
              ),
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = shown.length - 1; i >= 3; i--)
                      VibeMessage(
                        shown[i],
                        nextEvent: i + 1 < shown.length ? shown[i + 1] : null,
                        previousEvent: shown[i - 1],
                        displayReadMarker: false,
                        onSelect: (_) {},
                        onInfoTab: (_) {},
                        scrollToEventId: (_) {},
                        onSwipe: () {},
                        onMention: () {},
                        enterThread: null,
                        longPressSelect: false,
                        selected: false,
                        singleSelected: false,
                        timeline: timeline,
                        highlightMarker: false,
                        bigEmojis: const {},
                      ),
                    VibePhotoStack(pile, timeline: timeline),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final first = tester.takeException();
    if (shots != null) {
      await tester.runAsync(() async {
        final box = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('all')),
        );
        final image = await box.toImage(pixelRatio: 1.3);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$shots/chatp-photos${bubbles ? '-bubbles' : ''}.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    expect(first, isNull);
    expect(find.byIcon(KeeprIcons.download), findsWidgets);
    expect(find.textContaining('Same place, last year'), findsOneWidget);
    expect(find.textContaining('3 photos'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  test('a photo is as wide as its card, and never too tall', () {
    final room = Room(id: RoomId('!r:x.org'), client: client);
    Event photo(int w, int h) => Event(
      type: EventTypes.Message,
      eventId: EventId('\$p'),
      senderId: UserId('@g:x.org'),
      originServerTs: DateTime.now(),
      room: room,
      content: {
        'msgtype': MessageTypes.Image,
        'body': 'a.jpg',
        'info': {'w': w, 'h': h},
      },
    );
    final tall = VibeCards.mediaSize(photo(900, 1600), least: 0, most: 290);
    expect(tall.width, 200);
    expect(tall.height, 330);
    final wide = VibeCards.mediaSize(photo(1600, 900), least: 0, most: 290);
    expect(wide.width, 264);
    // beside a wide message it grows with it, up to what fits
    expect(
      VibeCards.mediaSize(photo(1600, 900), least: 280, most: 290).width,
      280,
    );
    expect(
      VibeCards.mediaSize(photo(1600, 900), least: 400, most: 290).width,
      290,
    );
  });
}

class _Me extends Client {
  _Me(DatabaseApi store) : super('Keepr photo test', database: store);
  @override
  UserId? get userID => UserId('@me:x.org');
}

class _State extends Fake implements MatrixState {
  @override
  final Client client;
  _State(this.client);
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => 'state';
}
