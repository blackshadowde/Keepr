// SPDX-License-Identifier: AGPL-3.0-or-later

// Fonts: an added one gets the height of Keepr's own, and each thickness is
// drawn as made. With KEEPR_SHOTS set to a folder it also saves a picture.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/vibe/vibe_font.dart';

Size _size(String family, String text, {FontWeight? weight}) {
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontFamily: family, fontSize: 40, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final s = p.size;
  p.dispose();
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> load(String family, List<String> files, {bool even = false}) {
    final l = FontLoader(family);
    for (final f in files) {
      final b = File(f).readAsBytesSync();
      l.addFont(
        Future.value(ByteData.sublistView(even ? VibeFont.even(b) : b)),
      );
    }
    return l.load();
  }

  setUpAll(() async {
    await load(VibeFont.own, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/GoogleSansFlex-$w.ttf',
    ]);
    await load(VibeFont.first, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
        'assets/fonts/LexendDeca-$w.ttf',
    ]);
    await load(VibeFont.round.id, [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/OpenRunde-$w.otf',
    ]);
    await load('raw', ['test/fonts/variable.ttf']);
    await load('even', ['test/fonts/variable.ttf'], even: true);
  });

  test('a line is as high in every font', () {
    final own = _size(VibeFont.own, 'Hxg').height;
    expect(_size(VibeFont.first, 'Hxg').height, closeTo(own, 1));
    expect(_size(VibeFont.round.id, 'Hxg').height, closeTo(own, 1));
    expect(_size('raw', 'Hxg').height, isNot(closeTo(own, 1)));
    expect(_size('even', 'Hxg').height, closeTo(own, 1));
  });

  test('bold is a thickness of its own', () {
    final f = VibeFont.round.id;
    final all = [
      for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700])
        _size(f, 'Hamburg', weight: w).width,
    ];
    for (var i = 1; i < all.length; i++) {
      expect(all[i], greaterThan(all[i - 1]));
    }
  });

  test('digits of a clock are as wide as each other', () {
    double wide(String t) {
      final p = TextPainter(
        text: TextSpan(
          text: t,
          style: const TextStyle(
            fontFamily: VibeFont.first,
            fontSize: 40,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return p.width;
    }

    expect(wide('11:11'), closeTo(wide('08:40'), .1));
  });

  test('something that is no font stays as it is', () {
    final b = Uint8List(40);
    expect(VibeFont.even(b), b);
  });

  test('only emojis, or words', () {
    expect(VibeBigEmoji.read('❤'), ['❤']);
    expect(VibeBigEmoji.read('😂 😂'), hasLength(2));
    expect(VibeBigEmoji.read('👍🏽🇴🇲1️⃣'), hasLength(3));
    expect(VibeBigEmoji.read('…'), isNull);
    expect(VibeBigEmoji.read('12'), isNull);
    expect(VibeBigEmoji.read('ok 👍'), isNull);
    expect(VibeBigEmoji.read(''), isNull);
    expect(VibeBigEmoji.sizeOf(1), greaterThan(VibeBigEmoji.sizeOf(2)));
  });

  testWidgets('side by side', (tester) async {
    final dir = Platform.environment['KEEPR_SHOTS'];
    if (dir == null) return;
    tester.view.physicalSize = const Size(900, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    Widget column(String family) => Expanded(
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: family, color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            const Text(
              'Chats',
              style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
            ),
            const Text(
              'Gowtham Reddy',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const Text(
              'Are we still on for tonight? 7:45 at the usual place.',
              style: TextStyle(fontSize: 17, height: 1.35),
            ),
            for (final w in [
              FontWeight.w400,
              FontWeight.w500,
              FontWeight.w600,
              FontWeight.w700,
            ])
              Container(
                height: 44,
                alignment: Alignment.center,
                width: 220,
                decoration: BoxDecoration(
                  color: const Color(0xFF4A4458),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  'Verify 11:32 AM',
                  style: TextStyle(fontSize: 16, fontWeight: w),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF17171C),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [
                  column(VibeFont.own),
                  column(VibeFont.round.id),
                  column('raw'),
                  column('even'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage();
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/fonts.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
