// SPDX-License-Identifier: AGPL-3.0-or-later

// Pages rise from the bottom, stay, and go back down.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/utils/custom_scroll_behaviour.dart';
import 'package:vibe/vibe/vibe_swipe.dart';

void main() {
  const page = Key('page');
  const home = Key('home');

  Future<NavigatorState> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {TargetPlatform.android: VibePageTransitionsBuilder()},
          ),
        ),
        scrollBehavior: CustomScrollBehavior(),
        home: const Scaffold(key: home, body: Text('Home')),
      ),
    );
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          key: page,
          body: Column(
            children: [
              const Text('Page'),
              const Spacer(),
              // like the picked files in the text box: few or many
              for (final n in [3, 30])
                SizedBox(
                  key: ValueKey('row$n'),
                  height: 80,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var i = 0; i < n; i++)
                        SizedBox(width: 72, child: Text('$n-$i')),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    // the first frame only lays the page out
    await tester.pump();
    await tester.pump();
    return nav;
  }

  double top(WidgetTester t) => t.getTopLeft(find.byKey(page)).dy;

  testWidgets('a page rises from the bottom and stays', (tester) async {
    await open(tester);
    final h = tester.getSize(find.byType(MaterialApp)).height;
    expect(top(tester), greaterThan(h * .9));
    var last = top(tester);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getTopLeft(find.byKey(page)).dx, 0);
      expect(top(tester), lessThanOrEqualTo(last));
      last = top(tester);
    }
    await tester.pumpAndSettle();
    expect(top(tester), 0);
    expect(tester.getSize(find.byKey(page)).height, h);
    expect(find.text('Page').hitTestable(), findsOneWidget);
  });

  testWidgets('back: it goes down at once', (tester) async {
    final nav = await open(tester);
    await tester.pumpAndSettle();
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(top(tester), greaterThan(20));
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
    expect(tester.getRect(find.byKey(home)).topLeft, Offset.zero);
  });

  testWidgets('pulling its top down closes it, a small pull does not', (
    tester,
  ) async {
    await open(tester);
    await tester.pumpAndSettle();
    var g = await tester.startGesture(const Offset(200, 30));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(top(tester), greaterThan(10));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pumpAndSettle();
    expect(top(tester), 0);

    g = await tester.startGesture(const Offset(200, 30));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, 22));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('swiping through a row on it does not close it', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    for (final n in [3, 30]) {
      for (final dx in [-300.0, 500.0]) {
        await tester.timedDragFrom(
          tester.getCenter(find.byKey(ValueKey('row$n'))) - Offset(dx / 2, 0),
          Offset(dx, 0),
          const Duration(milliseconds: 200),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(page), findsOneWidget);
        expect(top(tester), 0);
      }
    }
  });

  testWidgets('swiping right closes it, scrolling does not', (tester) async {
    await open(tester);
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(300, 400), const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(top(tester), 0);
    await tester.timedDragFrom(
      const Offset(60, 400),
      const Offset(600, 0),
      const Duration(milliseconds: 250),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsNothing);
  });

  testWidgets('a settings pane rises to the full page in one go', (
    tester,
  ) async {
    final nav = await open(tester);
    await tester.pumpAndSettle();
    const pane = Key('pane');
    nav.push(
      VibeSheetPageRoute<void>(
        builder: (_) => Scaffold(
          key: pane,
          body: ListView(
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('row $i')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double y() => tester.getTopLeft(find.byKey(pane)).dy;
    expect(y(), 0);
    // its list scrolls at once, and the pane stays
    await tester.drag(find.byKey(pane), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(y(), 0);
    expect(find.text('row 0').hitTestable(), findsNothing);
    await tester.drag(find.byKey(pane), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.byKey(pane), findsOneWidget);
    // from its top, a long pull down closes it
    final g = await tester.startGesture(const Offset(200, 60));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, 22));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byKey(pane), findsNothing);
  });
}
