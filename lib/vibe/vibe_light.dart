// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_swipe.dart' show VibeNoBackSwipe;

/// The app's glass: soft light in the theme's two colours behind every page,
/// and cards that let it through. Both can be set in Customisation; at 0 the
/// pages are plain and the cards solid.
@immutable
class VibeLight extends ThemeExtension<VibeLight> {
  /// How much shines through cards and panes, 0 to 1.
  final double clear;

  /// How strong the light behind the pages is, 0 to 1.
  final double glow;

  /// How much of the theme's colour is in pages and cards; 1 is the usual.
  final double colour;
  const VibeLight({this.clear = 0, this.glow = 0, this.colour = 0});

  static const off = VibeLight();

  /// As set in Customisation.
  static VibeLight get picked => VibeLight(
    clear: AppSettings.vibeSeeThrough.value.clamp(0, 100) / 100,
    glow: AppSettings.vibePageLight.value.clamp(0, 100) / 100,
    colour: AppSettings.vibePageColour.value.clamp(0, 200) / 100,
  );

  /// Bumped when it changes, so the whole app redraws in it.
  static final changes = ValueNotifier<int>(0);

  static VibeLight of(BuildContext context) =>
      Theme.of(context).extension<VibeLight>() ?? off;

  static bool _under(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Under>()?.on ?? false;

  /// A page's own colour: nothing where the light is already behind it.
  static Color page(BuildContext context, Color solid) =>
      _under(context) ? Colors.transparent : solid;

  /// A card on a page: it looks like [solid] on a plain page, and lets the
  /// light behind it through.
  static Color card(BuildContext context, Color solid) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return over(solid, cs.surface, of(context).clear * (dark ? .62 : .4));
  }

  /// [c] at full colour, for light and tints: many themes' first colours are
  /// pale. A grey stays grey.
  static Color vivid(Color c, {required bool dark}) {
    final h = HSLColor.fromColor(c);
    return h
        .withSaturation(
          h.saturation < .12 ? h.saturation : h.saturation.clamp(.5, .85),
        )
        .withLightness(dark ? .6 : .55)
        .toColor();
  }

  static Color tinted(BuildContext context, Color c, double by) {
    final cs = Theme.of(context).colorScheme;
    return of(context)._mix(cs, c, by);
  }

  Color _mix(ColorScheme cs, Color c, double by) => colour <= 0
      ? c
      : Color.lerp(
          c,
          vivid(cs.primary, dark: cs.brightness == Brightness.dark),
          by * colour,
        )!;

  /// The theme's colours with its first one in pages and cards. Pure black
  /// pages stay black.
  ColorScheme tint(ColorScheme cs) {
    if (colour <= 0) return cs;
    Color page(Color c) => c == Colors.black ? c : _mix(cs, c, .055);
    return cs.copyWith(
      surface: page(cs.surface),
      surfaceDim: page(cs.surfaceDim),
      surfaceContainerLowest: page(cs.surfaceContainerLowest),
      surfaceContainerLow: _mix(cs, cs.surfaceContainerLow, .075),
      surfaceContainer: _mix(cs, cs.surfaceContainer, .09),
      surfaceContainerHigh: _mix(cs, cs.surfaceContainerHigh, .11),
      surfaceContainerHighest: _mix(cs, cs.surfaceContainerHighest, .13),
      outlineVariant: _mix(cs, cs.outlineVariant, .08),
    );
  }

  @visibleForTesting
  static Color over(Color solid, Color page, double clear) {
    if (clear <= 0 || solid.a < 1) return solid;
    final left = 1 - clear;
    double part(double here, double there) =>
        (there + (here - there) / left).clamp(0.0, 1.0);
    return Color.from(
      alpha: left,
      red: part(solid.r, page.r),
      green: part(solid.g, page.g),
      blue: part(solid.b, page.b),
    );
  }

  /// The light's second colour: the theme's third one, or a neighbour of the
  /// first where that is only a grey.
  static Color partner(ColorScheme cs) {
    if (HSVColor.fromColor(cs.tertiary).saturation > .16) return cs.tertiary;
    final p = HSVColor.fromColor(cs.primary);
    return p.withHue((p.hue + 38) % 360).toColor();
  }

  @override
  VibeLight copyWith({double? clear, double? glow, double? colour}) =>
      VibeLight(
        clear: clear ?? this.clear,
        glow: glow ?? this.glow,
        colour: colour ?? this.colour,
      );

  @override
  VibeLight lerp(VibeLight? other, double t) => other == null
      ? this
      : VibeLight(
          clear: ui.lerpDouble(clear, other.clear, t)!,
          glow: ui.lerpDouble(glow, other.glow, t)!,
          colour: ui.lerpDouble(colour, other.colour, t)!,
        );

  @override
  bool operator ==(Object other) =>
      other is VibeLight &&
      other.clear == clear &&
      other.glow == glow &&
      other.colour == colour;

  @override
  int get hashCode => Object.hash(clear, glow, colour);
}

/// The light is behind what's in here, so pages don't paint over it.
class _Under extends InheritedWidget {
  final bool on;
  const _Under({required this.on, required super.child});

  @override
  bool updateShouldNotify(_Under old) => on != old.on;
}

/// A page with the light behind it. It covers what's under it, and is always
/// the same shape, so a page keeps its place when the light is switched.
class VibePageLight extends StatelessWidget {
  final Widget child;
  const VibePageLight({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final dark = cs.brightness == Brightness.dark;
    // pure black stays black
    final on = VibeLight.of(context).glow > 0 && cs.surface != Colors.black;
    return _Under(
      on: on,
      child: Theme(
        data: on
            ? theme.copyWith(
                scaffoldBackgroundColor: Colors.transparent,
                appBarTheme: theme.appBarTheme.copyWith(
                  backgroundColor: Colors.transparent,
                ),
              )
            : theme,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                // drawn once, not with every message that moves over it
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: on
                        ? _Light(
                            page: cs.surface,
                            first: VibeLight.vivid(cs.primary, dark: dark),
                            second: VibeLight.vivid(
                              VibeLight.partner(cs),
                              dark: dark,
                            ),
                            strength:
                                VibeLight.of(context).glow *
                                (dark ? .24 : .17),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _Light extends CustomPainter {
  final Color page, first, second;
  final double strength;
  const _Light({
    required this.page,
    required this.first,
    required this.second,
    required this.strength,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = page);
    void light(Color c, double strong, double x, double y, double reach) {
      canvas.drawRect(
        all,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(size.width * x, size.height * y),
            size.width * reach,
            [
              c.withValues(alpha: strong),
              c.withValues(alpha: strong * .42),
              c.withValues(alpha: 0),
            ],
            const [0, .45, 1],
          ),
      );
    }

    light(first, strength, .08, .04, 1.15);
    light(second, strength * .75, 1.05, .42, .95);
    light(first, strength * .8, .3, 1.02, .95);
  }

  @override
  bool shouldRepaint(_Light old) =>
      old.page != page ||
      old.first != first ||
      old.second != second ||
      old.strength != strength;
}

/// Customisation > Glass: the sliders.
class VibeLightRows extends StatefulWidget {
  const VibeLightRows({super.key});

  @override
  State<VibeLightRows> createState() => _VibeLightRowsState();
}

class _VibeLightRowsState extends State<VibeLightRows> {
  Widget _row(String title, AppSettings<int> what, {int most = 100}) {
    final text = Theme.of(context).textTheme.bodyLarge ?? const TextStyle();
    final v = what.value.clamp(0, most);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: text.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: VibeSettingsStyle.text(context),
                  ),
                ),
              ),
              Text(
                '$v%',
                style: text.copyWith(
                  fontSize: 14,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                  color: VibeSettingsStyle.text2(context),
                ),
              ),
            ],
          ),
          VibeNoBackSwipe(
            child: Slider.adaptive(
              max: most.toDouble(),
              divisions: 10,
              value: v.toDouble(),
              semanticFormatterCallback: (d) => '$title, ${d.round()}%',
              onChanged: (d) async {
                if (d.round() == what.value) return;
                await what.setItem(d.round());
                VibeLight.changes.value++;
                if (mounted) setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => VibeCard(
    children: [
      _row('See-through', AppSettings.vibeSeeThrough),
      _row('Light behind the pages', AppSettings.vibePageLight),
      _row('Colour in the background', AppSettings.vibePageColour, most: 200),
    ],
  );
}

/// What's behind a pane, out of focus. Tablets have too many pixels for it.
class VibePaneBlur extends StatelessWidget {
  final bool on;

  /// The pane has a handle at its top: drawn here, so it's on the blur.
  final bool handle;
  final Widget child;
  const VibePaneBlur({
    required this.on,
    required this.child,
    this.handle = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) => on
      ? ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: !handle
                ? child
                : Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 48),
                        child: child,
                      ),
                    ],
                  ),
          ),
        )
      : child;
}
