import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';
import 'package:vibe/vibe/vibe_swipe.dart';

const _page = Color(0xFF1A191E), _card = Color(0xFF252429);

ThemeData _theme(VibeLight light, {Color page = _page}) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF5865F2),
    brightness: Brightness.dark,
  ).copyWith(surface: page),
  scaffoldBackgroundColor: page,
  extensions: [light],
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: VibePageTransitionsBuilder(),
      TargetPlatform.linux: VibePageTransitionsBuilder(),
    },
  ),
);

void main() {
  test('a see-through card looks the same on a plain page', () {
    final c = VibeLight.over(_card, _page, .43);
    expect(c.a, closeTo(.57, .001));
    final seen = Color.alphaBlend(c, _page);
    expect((seen.r - _card.r).abs(), lessThan(.01));
    expect((seen.g - _card.g).abs(), lessThan(.01));
    expect((seen.b - _card.b).abs(), lessThan(.01));
    // at 0 it's solid
    expect(VibeLight.over(_card, _page, 0), _card);
  });

  test('a grey third colour is swapped for a neighbour of the first', () {
    final cs = ColorScheme.fromSeed(seedColor: const Color(0xFF5865F2));
    final grey = cs.copyWith(tertiary: const Color(0xFF949BA4));
    expect(
      HSVColor.fromColor(VibeLight.partner(grey)).saturation,
      greaterThan(.16),
    );
  });

  test('the theme colour goes into pages, but not into pure black', () {
    final cs = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7A5CC0),
      brightness: Brightness.dark,
    ).copyWith(surface: _page);
    const light = VibeLight(colour: 1);
    final t = light.tint(cs);
    expect(t.surface.b, greaterThan(cs.surface.b));
    expect(t.onSurface, cs.onSurface);
    expect(
      light.tint(cs.copyWith(surface: Colors.black)).surface,
      Colors.black,
    );
    expect(VibeLight.off.tint(cs), cs);
    // words stay easy to read on every card
    for (final c in [t.surface, t.surfaceContainer, t.surfaceContainerHighest]) {
      final a = cs.onSurfaceVariant.computeLuminance();
      final b = c.computeLuminance();
      expect((a + .05) / (b + .05), greaterThan(4.5));
    }
  });

  testWidgets('pages are clear over the light, questions are not', (
    tester,
  ) async {
    const on = VibeLight(clear: .7, glow: .7);
    late BuildContext inPage;
    Widget app(VibeLight light, {Color page = _page}) => MaterialApp(
      theme: _theme(light, page: page),
      themeAnimationDuration: Duration.zero,
      home: StatefulBuilder(
        builder: (context, set) {
          inPage = context;
          return Scaffold(
            body: TextField(controller: _words, key: const ValueKey('box')),
          );
        },
      ),
    );
    Color scaffold() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(Scaffold).first,
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;

    await tester.pumpWidget(app(on));
    expect(scaffold().a, 0);
    expect(VibeLight.page(inPage, _page).a, 0);
    expect(VibeLight.card(inPage, _card).a, lessThan(1));

    // what opens over a page paints its own colour
    Color? asked;
    showDialog<void>(
      context: inPage,
      builder: (c) {
        asked = VibeLight.page(c, _page);
        return const SizedBox();
      },
    );
    await tester.pumpAndSettle();
    expect(asked, _page);
    Navigator.of(inPage).pop();
    await tester.pumpAndSettle();

    // switched off, the page is as before and keeps what was written
    await tester.enterText(find.byKey(const ValueKey('box')), 'half a word');
    await tester.pumpWidget(app(VibeLight.off));
    await tester.pumpAndSettle();
    expect(scaffold(), _page);
    expect(VibeLight.card(inPage, _card), _card);
    expect(find.text('half a word'), findsOneWidget);

    // pure black has no light
    await tester.pumpWidget(app(on, page: Colors.black));
    await tester.pumpAndSettle();
    expect(scaffold(), Colors.black);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a living portrait has a black page under a light theme', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    late Color page, words;
    var under = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7A5CC0)),
          extensions: const [VibeLight(clear: .7, glow: .7)],
        ),
        home: VibePageLight(
          child: VibePortraitTheme(
            on: true,
            child: Builder(
              builder: (context) {
                final cs = Theme.of(context).colorScheme;
                page = VibeLight.page(context, cs.surface);
                words = cs.onSurface;
                under = page.a < 1;
                return Scaffold(backgroundColor: page);
              },
            ),
          ),
        ),
      ),
    );
    expect(under, false);
    expect(page.computeLuminance(), lessThan(.02));
    expect(words.computeLuminance(), greaterThan(.5));
  });
}

final _words = TextEditingController();
