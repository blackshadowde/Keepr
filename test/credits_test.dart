// SPDX-License-Identifier: AGPL-3.0-or-later

// The credits page: everyone Keepr is built on is named, nothing runs out of
// the screen, and the mark comes to rest.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/vibe/vibe_credits.dart';

final _key = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name) async {
  final dir = Platform.environment['KEEPR_SHOTS'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final b = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final data = await (await b.toImage(
      pixelRatio: 1.5,
    )).toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('GoogleSansFlex');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(
        File(
          'assets/fonts/GoogleSansFlex-$w.ttf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
    }
    await font.load();
    final icons = Platform.environment['KEEPR_ICONS'];
    await (FontLoader('KeeprIcons')..addFont(
          File(
            'assets/fonts/KeeprIcons.ttf',
          ).readAsBytes().then((b) => ByteData.sublistView(b)),
        ))
        .load();
    if (icons != null) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          File(icons).readAsBytes().then((b) => ByteData.sublistView(b)),
        );
      await loader.load();
    }
  });

  for (final (name, bright, size) in [
    ('credits-dark', Brightness.dark, const Size(390, 1040)),
    ('credits-light', Brightness.light, const Size(390, 1040)),
    ('credits-small', Brightness.dark, const Size(320, 1100)),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'GoogleSansFlex',
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF5865F2),
                brightness: bright,
              ),
            ),
            home: const Scaffold(body: VibeCreditsSheet()),
          ),
        ),
      );
      if (name == 'credits-dark') {
        await tester.pump(const Duration(milliseconds: 1300));
        await _shoot(tester, 'credits-typing');
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), null);
      for (final who in ['Ashish', 'FluffyChat', 'Matrix', 'ntfy']) {
        expect(find.text(who), findsOneWidget);
      }
      await _shoot(tester, name);
      // again from the start
      await tester.tap(find.text('Private chat'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, true);
      await tester.pumpAndSettle();
    });
  }
}
