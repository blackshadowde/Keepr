// SPDX-License-Identifier: AGPL-3.0-or-later

// Picked files stay inside the text box and open full screen.
import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';
import 'package:vibe/vibe/vibe_pending_preview.dart';

void main() {
  final dot = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );
  XFile photo(int i) =>
      XFile.fromData(dot, name: 'p$i.png', mimeType: 'image/png');

  Future<List<XFile>> show(WidgetTester tester, List<XFile> files) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, set) => Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                key: const Key('box'),
                width: 300,
                child: VibePendingFilesStrip(
                  files: files,
                  onRemove: (f) => set(() => files.remove(f)),
                  onOpen: (f, from) => VibePendingPreview.open(
                    context,
                    files: files,
                    first: f,
                    from: from,
                    onRemove: (f) => set(() => files.remove(f)),
                    onReplace: (_, _) {},
                    onOptions: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    return files;
  }

  testWidgets('sliding them never leaves the text box', (tester) async {
    await show(tester, [for (var i = 0; i < 12; i++) photo(i)]);
    final box = tester.getRect(find.byKey(const Key('box')));
    final clip = find.descendant(
      of: find.byType(VibePendingFilesStrip),
      matching: find.byWidgetPredicate(
        (w) => w is ClipRRect && w.clipper != null,
      ),
    );
    expect(clip, findsOneWidget);
    final cut = tester
        .widget<ClipRRect>(clip)
        .clipper!
        .getClip(tester.getSize(clip))
        .outerRect
        .shift(tester.getTopLeft(clip));
    expect(cut.left, greaterThanOrEqualTo(box.left));
    expect(cut.right, lessThanOrEqualTo(box.right));
    expect(cut.top, greaterThanOrEqualTo(box.top));
    await tester.drag(find.byType(VibePendingFilesStrip), const Offset(-150, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap opens it full screen; swipe, remove, close', (
    tester,
  ) async {
    final files = await show(tester, [for (var i = 0; i < 3; i++) photo(i)]);
    final strip = tester.getRect(find.byType(VibePendingFilesStrip));
    await tester.tapAt(strip.bottomLeft + const Offset(30, -30));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VibePendingPreview), findsOneWidget);
    expect(
      tester.getSize(find.byType(PageView)),
      tester.getSize(find.byType(MaterialApp)),
    );
    expect(find.text('1 of 3'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2 of 3'), findsOneWidget);

    await tester.tap(find.byIcon(KeeprIcons.delete));
    await tester.pump(const Duration(seconds: 1));
    expect(files.length, 2);
    expect(find.text('2 of 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VibePendingPreview), findsNothing);
    expect(files.length, 2);
  });
}
