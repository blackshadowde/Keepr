// SPDX-License-Identifier: AGPL-3.0-or-later

// The hold menu and the notices: what a tap, a slide and time do. With
// KEEPR_SHOTS set to a folder it also saves pictures.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_slash.dart';

final _shotKey = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name) async {
  final dir = Platform.environment['KEEPR_SHOTS'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final b =
        _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(data!.buffer.asUint8List());
  });
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool own;
  final ValueChanged<BuildContext>? onHold;
  const _Bubble(this.text, {this.own = false, this.onHold});

  @override
  Widget build(BuildContext context) {
    final color = own ? const Color(0xFF4A4458) : const Color(0xFF2B3340);
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Builder(
        builder: (row) => GestureDetector(
          onLongPressStart: (_) => onHold?.call(row),
          onLongPressMoveUpdate: (d) => VibeDropMenu.move(d.globalPosition),
          onLongPressEnd: (d) => VibeDropMenu.release(d.globalPosition),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: MetaData(
              metaData: VibeSlashBubble(color),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 270),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  text,
                  style: const TextStyle(color: Colors.white, fontSize: 15.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands where the chat's bar is.
class _Bar extends StatefulWidget {
  const _Bar();
  @override
  State<_Bar> createState() => _BarState();
}

class _BarState extends State<_Bar> {
  @override
  void initState() {
    super.initState();
    VibeNotices.bar(context);
  }

  @override
  void dispose() {
    VibeNotices.unbar(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    alignment: Alignment.centerLeft,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(28),
    ),
    child: const Text('Gowtham'),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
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

  final did = <String>[];

  Future<BuildContext> open(
    WidgetTester tester, {
    Size size = const Size(412, 915),
    bool light = false,
    int more = 0,
  }) async {
    did.clear();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(VibeDropMenu.warm);
    late BuildContext chat;
    void hold(BuildContext row, bool own) {
      VibeDropMenu.hold(row.findRenderObject()! as RenderBox);
      final held = VibeDropMenu.take()!;
      expect(held.color, isNotNull);
      VibeDropMenu.show(
        chat,
        held: held,
        own: own,
        actions: [
          for (final (g, l) in [
            (VibeGlyph.reply, 'Reply'),
            (VibeGlyph.copy, 'Copy'),
            (VibeGlyph.forward, 'Forward'),
            (VibeGlyph.delete, 'Delete'),
            (VibeGlyph.more, 'More'),
            for (var i = 0; i < more; i++) (VibeGlyph.star, 'Star $i'),
          ])
            VibeDropAction(g, l, () => did.add(l), danger: l == 'Delete'),
        ],
        onReact: did.add,
        onAllEmoji: () => did.add('all'),
      );
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: _shotKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: light ? Brightness.light : Brightness.dark,
            colorSchemeSeed: const Color(0xFF7C8CF8),
            fontFamily: 'GoogleSansFlex',
          ),
          builder: (_, child) =>
              VibeNoticeHost(child: VibeMessenger(child: child!)),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, _) => Scaffold(
                  body: Builder(
                    builder: (context) {
                      chat = context;
                      return SafeArea(
                        child: Column(
                          children: [
                            const _Bar(),
                            const Spacer(),
                            const _Bubble('Are we still on for tonight?'),
                            _Bubble(
                              'Yes, 7 at the usual place',
                              own: true,
                              onHold: (c) => hold(c, true),
                            ),
                            const Spacer(),
                            _Bubble(
                              'Bring the photos from the drive, everyone wants '
                              'to see them',
                              onHold: (c) => hold(c, false),
                            ),
                            const SizedBox(height: 30),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return chat;
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  for (final (name, size, light) in [
    ('phone', const Size(412, 915), false),
    ('light', const Size(412, 915), true),
    ('tablet', const Size(1280, 800), false),
  ])
    testWidgets('a drop becomes the menu: $name', (tester) async {
      await open(tester, size: size, light: light);
      final at = tester.getCenter(find.textContaining('7 at the usual'));
      final g = await tester.startGesture(at);
      await tester.pump(const Duration(milliseconds: 600));
      for (final (i, ms) in [112, 64, 64, 96, 700].indexed) {
        await run(tester, ms);
        await _shoot(tester, 'drop_${name}_$i');
      }
      // lifting where it was held leaves it open
      await g.up();
      await run(tester, 200);
      expect(find.text('Forward'), findsOneWidget);
      // everything fits on the screen, nothing on top of anything
      final screen = Offset.zero & size;
      final rows = [
        for (final t in ['Reply', 'Copy', 'Forward', 'More', 'Delete'])
          tester.getRect(find.text(t)),
      ];
      for (final (i, r) in rows.indexed) {
        expect(screen.contains(r.topLeft), true);
        expect(screen.contains(r.bottomRight), true);
        if (i > 0) expect(r.top, greaterThan(rows[i - 1].bottom));
      }
      await tester.tap(find.text('Forward'));
      await run(tester, 160);
      await _shoot(tester, 'drop_${name}_back');
      await run(tester, 1200);
      expect(did, ['Forward']);
      expect(find.text('Forward'), findsNothing);
    });

  testWidgets('slide onto an action, tap a face, tap beside', (tester) async {
    await open(tester);
    final low = tester.getCenter(find.textContaining('Bring the photos'));
    // low on the screen: the menu opens over it
    var g = await tester.startGesture(low);
    await tester.pump(const Duration(milliseconds: 600));
    await run(tester, 900);
    final copy = tester.getCenter(find.text('Copy'));
    expect(copy.dy, lessThan(low.dy));
    await g.moveTo(low.translate(2, -30));
    await g.moveTo(copy);
    await run(tester, 200);
    await _shoot(tester, 'drop_slide');
    await g.up();
    await run(tester, 1200);
    expect(did, ['Copy']);

    g = await tester.startGesture(low);
    await tester.pump(const Duration(milliseconds: 600));
    await run(tester, 900);
    await g.up();
    await tester.tapAt(tester.getCenter(find.byWidgetPredicate(
        (w) => w is VibeAnimatedEmoji && w.emoji == '😂',
      )));
    await run(tester, 1200);
    expect(did, ['Copy', '😂']);

    g = await tester.startGesture(low);
    await tester.pump(const Duration(milliseconds: 600));
    await run(tester, 900);
    await g.up();
    await tester.tapAt(tester.getCenter(find.byIcon(KeeprIcons.add)));
    await run(tester, 1200);
    expect(did, ['Copy', '😂', 'all']);

    g = await tester.startGesture(low);
    await tester.pump(const Duration(milliseconds: 600));
    await run(tester, 900);
    await g.up();
    await tester.tapAt(const Offset(400, 120));
    await run(tester, 1200);
    expect(did, hasLength(3));
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('many actions on a short screen still fit', (tester) async {
    await open(tester, size: const Size(740, 360), more: 4);
    final g = await tester.startGesture(
      tester.getCenter(find.textContaining('7 at the usual')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await run(tester, 1000);
    await g.up();
    expect(tester.getRect(find.text('Reply')).top, greaterThanOrEqualTo(0));
    expect(tester.getRect(find.text('Delete')).bottom, lessThan(360));
    await _shoot(tester, 'drop_short');
    await tester.tap(find.text('More'));
    await run(tester, 1200);
    expect(did, ['More']);
  });

  testWidgets('notices', (tester) async {
    final chat = await open(tester);
    void bar(String words, {SnackBarAction? action}) => ScaffoldMessenger.of(
      chat,
    ).showSnackBar(SnackBar(content: Text(words), action: action));

    bar('Copied');
    await run(tester, 96);
    await _shoot(tester, 'note_1');
    await run(tester, 900);
    await _shoot(tester, 'note_2');
    expect(find.byType(SnackBar), findsNothing);
    // under the bar, and in its middle
    final r = tester.getRect(find.text('Copied'));
    expect(r.top, greaterThan(tester.getRect(find.byType(_Bar)).bottom));
    // gone by itself
    await run(tester, 4500);
    expect(find.text('Copied'), findsNothing);

    // an action does its thing and sends it away
    bar(
      'Scheduled for 8:30 PM',
      action: SnackBarAction(label: 'View', onPressed: () => did.add('view')),
    );
    await run(tester, 900);
    await _shoot(tester, 'note_3');
    await tester.tap(find.text('View'));
    await run(tester, 900);
    expect(did, ['view']);
    expect(find.text('View'), findsNothing);

    // long words wrap and stay on the screen
    bar(
      'Could not use that picture: the server said it is larger than what it '
      'takes, 50 MB, try a smaller one',
    );
    await run(tester, 900);
    await _shoot(tester, 'note_4');
    final long = tester.getRect(find.textContaining('Could not use'));
    expect(long.left, greaterThan(12));
    expect(long.right, lessThan(400));
    // flicked away
    await tester.fling(
      find.textContaining('Could not use'),
      const Offset(0, -60),
      900,
    );
    await run(tester, 900);
    expect(find.textContaining('Could not use'), findsNothing);

    // saving, then saved, in one capsule
    final looks = [
      for (final c in [Colors.teal, Colors.orange, Colors.indigo])
        ColoredBox(color: c),
    ];
    final id = VibeNotices.show(
      VibeNotice(
        'Saving 2 of 5',
        face: VibeNoticePile(looks, done: .4),
        stay: VibeNotice.forever,
      ),
    );
    await run(tester, 6000);
    await _shoot(tester, 'note_5');
    expect(find.text('Saving 2 of 5'), findsOneWidget);
    VibeNotices.change(id, const VibeNotice('Saving 3 of 5'));
    await run(tester, 300);
    expect(find.text('Saving 3 of 5'), findsOneWidget);
    VibeNotices.show(
      VibeNotice(
        '5 photos saved',
        face: VibeNoticePile(looks),
        action: 'View',
      ),
    );
    await run(tester, 900);
    await _shoot(tester, 'note_6');

    var gone = 0;
    VibeNotices.show(
      VibeNotice(
        'Device not verified',
        face: const VibeNoticeMark(VibeNoticeKind.shield),
        critical: true,
        action: 'Verify',
        onGone: () => gone++,
      ),
    );
    await run(tester, 900);
    await _shoot(tester, 'note_7');
    await run(tester, 9000);
    expect(gone, 1);

    // a short drop says nothing, a longer one does, and so does coming back
    VibeNotices.line(online: false);
    await run(tester, 3000);
    VibeNotices.line(online: true);
    await run(tester, 5000);
    expect(find.text('No connection'), findsNothing);
    expect(find.text('Back online'), findsNothing);
    VibeNotices.line(online: false);
    await run(tester, 7200);
    await _shoot(tester, 'note_8');
    expect(find.text('No connection'), findsOneWidget);
    VibeNotices.line(online: true);
    await run(tester, 900);
    await _shoot(tester, 'note_9');
    expect(find.text('Back online'), findsOneWidget);
    await run(tester, 5000);
  });
}
