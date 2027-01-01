// SPDX-License-Identifier: AGPL-3.0-or-later

// Keepr's classic style: white or near-black pages, one accent colour, grey
// and accent message bubbles, plain lists. The playful parts are switches in
// Look, off to begin with.
import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/client_manager.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_theme_set.dart';
import 'package:vibe/widgets/theme_builder.dart';

abstract class VibeClassic {
  /// Plain lists, tabs and settings instead of cards and chips.
  static bool get on => AppSettings.vibeClassic.value;

  static const colours = <(String, Color)>[
    ('Blue', Color(0xFF2068F8)),
    ('Green', Color(0xFF2F6B52)),
    ('Purple', Color(0xFF7A4FC2)),
    ('Rose', Color(0xFFB3426B)),
    ('Amber', Color(0xFFA65518)),
    ('Graphite', Color(0xFF3E4651)),
  ];

  /// Someone who just installed Keepr starts with it. Who has used Keepr
  /// before keeps the look they know.
  static Future<void> firstStart() async {
    final s = AppSettings.store;
    if (s.containsKey(AppSettings.vibeClassic.key)) return;
    final known =
        s.containsKey('keepr_theme') ||
        AppSettings.vibeTermsAccepted.value > 0 ||
        (s.getStringList(ClientManager.clientNamespace) ?? const []).isNotEmpty;
    if (known) return AppSettings.vibeClassic.setItem(false);
    await s.setString('keepr_theme', VibeClassicTheme.first);
    await _set(true);
  }

  /// Changes the whole look at once; each part can be changed after.
  static Future<void> choose(BuildContext context, bool classic) async {
    final tc = ThemeController.of(context);
    await _set(classic);
    await tc.setTheme(classic ? VibeClassicTheme.first : 'keepr');
    VibeLight.changes.value++;
  }

  static Future<void> _set(bool classic) async {
    await AppSettings.vibeTheirColour.setItem(classic ? 'plain' : 'own');
    await AppSettings.vibeEffects.setItem(!classic);
    await glass(!classic);
    await VibeBuddy.set(inChat: !classic);
    await AppSettings.vibeClassic.setItem(classic);
  }

  /// See-through cards and the light behind pages. The chat's bar is
  /// see-through either way.
  static bool get hasGlass => AppSettings.vibePageLight.value > 0;

  static Future<void> glass(bool on) async {
    await AppSettings.vibeSeeThrough.setItem(on ? 70 : 0);
    await AppSettings.vibePageLight.setItem(on ? 70 : 0);
    await AppSettings.vibePageColour.setItem(on ? 100 : 0);
    VibeLight.changes.value++;
  }

  /// Your bubbles are the accent itself with white words, also in the dark.
  static bool bubbles(ColorScheme cs) => on && cs.onPrimaryFixed == Colors.white;

  /// Under a count of new messages.
  static Color unread(ColorScheme cs) =>
      bubbles(cs) ? cs.primaryFixed : const Color(0xFFF23F43);

  /// Behind the first letter of someone without a picture: quiet, and the
  /// same for the same person.
  static ({Color fill, Color ink}) letter(String name, bool dark) {
    final h = const [212.0, 152.0, 268.0, 338.0, 28.0, 190.0][name.codeUnits
            .fold(0, (a, b) => (a * 31 + b) & 0xFFFFFF) %
        6];
    return dark
        ? (
            fill: HSLColor.fromAHSL(1, h, .24, .26).toColor(),
            ink: HSLColor.fromAHSL(1, h, .45, .82).toColor(),
          )
        : (
            fill: HSLColor.fromAHSL(1, h, .42, .89).toColor(),
            ink: HSLColor.fromAHSL(1, h, .45, .32).toColor(),
          );
  }
}

/// The classic colours round one accent.
class VibeClassicTheme extends VibeThemeSet {
  final Color accent;
  const VibeClassicTheme(this.accent, String id)
    : super(
        id,
        'Classic',
        accent,
        accent,
        accent,
        accent,
        accent,
        accent,
        const Color(0xFFFFFFFF),
        const Color(0xFF101113),
      );

  static const _id = 'classic:';
  static final first = idOf(VibeClassic.colours.first.$2);

  static String idOf(Color c) =>
      '$_id${c.toARGB32().toRadixString(16).padLeft(8, '0')}';

  static VibeClassicTheme? byId(String id) {
    if (!id.startsWith(_id)) return null;
    final c = int.tryParse(id.substring(_id.length), radix: 16);
    return c == null ? null : VibeClassicTheme(Color(c), id);
  }

  @override
  ColorScheme scheme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    Color mix(Color under, double by) =>
        Color.alphaBlend(accent.withValues(alpha: by), under);
    // on near-black the accent is lighter, so small words stay readable
    final h = HSLColor.fromColor(accent);
    final lit = dark
        ? h
              .withLightness(.72)
              .withSaturation(h.saturation.clamp(0, .95))
              .toColor()
        : accent;
    final ink = dark ? const Color(0xFFF1F2F4) : const Color(0xFF14161A);
    final quiet = dark ? const Color(0xFF9CA3AE) : const Color(0xFF5A616C);
    final page = dark ? const Color(0xFF101113) : const Color(0xFFFFFFFF);
    final soft = dark ? const Color(0xFF1A1C1F) : const Color(0xFFF2F3F5);
    final high = dark ? const Color(0xFF24272B) : const Color(0xFFECEEF1);
    final top = dark ? const Color(0xFF2F3338) : const Color(0xFFE3E6EA);
    final pale = mix(page, dark ? .32 : .13);
    return ColorScheme(
      brightness: brightness,
      primary: lit,
      onPrimary: dark ? const Color(0xFF0B1220) : Colors.white,
      primaryContainer: pale,
      onPrimaryContainer: ink,
      // the accent as it was picked: your bubbles
      primaryFixed: accent,
      onPrimaryFixed: Colors.white,
      secondary: quiet,
      onSecondary: page,
      secondaryContainer: high,
      onSecondaryContainer: ink,
      tertiary: lit,
      onTertiary: dark ? const Color(0xFF0B1220) : Colors.white,
      tertiaryContainer: pale,
      onTertiaryContainer: ink,
      error: dark ? const Color(0xFFFF8A80) : const Color(0xFFC62828),
      onError: dark ? const Color(0xFF3B0906) : Colors.white,
      errorContainer: dark ? const Color(0xFF4A1512) : const Color(0xFFFBE3E1),
      onErrorContainer: dark ? const Color(0xFFFFDAD6) : const Color(0xFF7A1414),
      surface: page,
      onSurface: ink,
      surfaceDim: page,
      surfaceBright: dark ? top : page,
      surfaceContainerLowest: page,
      surfaceContainerLow: dark ? const Color(0xFF151719) : const Color(0xFFF8F9FA),
      surfaceContainer: soft,
      surfaceContainerHigh: high,
      surfaceContainerHighest: top,
      onSurfaceVariant: quiet,
      outline: dark ? const Color(0xFF6B727D) : const Color(0xFF8A919C),
      outlineVariant: dark ? const Color(0xFF2A2D32) : const Color(0xFFE0E3E7),
      inverseSurface: ink,
      onInverseSurface: page,
      inversePrimary: accent,
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceTint: Colors.transparent,
    );
  }
}
