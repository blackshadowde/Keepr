// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_font.dart';
import 'package:vibe/vibe/vibe_palette.dart';
import 'package:vibe/vibe/vibe_panes.dart';
import 'package:vibe/vibe/vibe_theme_set.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract class VibeThemes {
  static const double columnWidth = 380.0;

  static const double maxTimelineWidth = columnWidth * 2;

  static const double navRailWidth = 80.0;

  static bool isColumnModeByWidth(double width) =>
      width > columnWidth * 2 + navRailWidth;

  /// The chats stay on the left (tablets, both ways up).
  static bool isColumnMode(BuildContext context) {
    if (VibePanes.of(context) != null) return true;
    final size = MediaQuery.sizeOf(context);
    return isColumnModeByWidth(size.width) ||
        (size.width >= 700 && size.height >= 700);
  }

  /// A chat's details fit beside it.
  static bool isThreeColumnMode(BuildContext context) =>
      (VibePanes.of(context) ?? 0) >= 840;

  static LinearGradient backgroundGradient(BuildContext context, int alpha) {
    final colorScheme = Theme.of(context).colorScheme;
    return LinearGradient(
      begin: Alignment.topCenter,
      colors: [
        colorScheme.primaryContainer.withAlpha(alpha),
        colorScheme.secondaryContainer.withAlpha(alpha),
        colorScheme.tertiaryContainer.withAlpha(alpha),
        colorScheme.primaryContainer.withAlpha(alpha),
      ],
    );
  }

  static const Duration animationDuration = Duration(milliseconds: 250);
  static const Curve animationCurve = Curves.easeInOut;

  static ThemeData buildTheme(
    BuildContext context,
    Brightness requestedBrightness, [
    Color? seed,
  ]) {
    // the Glass look is always dark (light text on the wallpaper)
    final brightness =
        VibePalette.isGlass ? Brightness.dark : requestedBrightness;
    // Vibe: Discord palette unless another look (wallpaper, glass) is on
    var colorScheme = VibePalette.scheme(brightness) ??
        (brightness == Brightness.dark
            ? VibePalette.keeprDark
            : VibePalette.keeprLight);
    // pure black (Settings > Customisation): black page in dark mode
    if (brightness == Brightness.dark && VibePalette.pureBlack) {
      colorScheme = VibeThemeSet.black(colorScheme);
    }
    colorScheme = VibeLight.picked.tint(colorScheme);
    final isColumnMode = VibeThemes.isColumnMode(context);
    final dividerColor = brightness == Brightness.dark
        ? colorScheme.surfaceContainerHighest
        : colorScheme.surfaceContainer;
    final base = ThemeData(
      visualDensity: VisualDensity.standard,
      useMaterial3: true,
      fontFamily: VibePalette.fontFamily,
      // letters your own font doesn't have
      fontFamilyFallback: const [VibeFont.own],
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: [VibeLight.picked],
      dividerColor: dividerColor,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: VibePageTransitionsBuilder(),
          TargetPlatform.iOS: VibePageTransitionsBuilder(),
          TargetPlatform.linux: VibePageTransitionsBuilder(),
          TargetPlatform.macOS: VibePageTransitionsBuilder(),
          TargetPlatform.windows: VibePageTransitionsBuilder(),
        },
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          iconColor: colorScheme.onSurface,
          disabledIconColor: colorScheme.onSurface,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: colorScheme.onSurface.withAlpha(128),
        selectionHandleColor: colorScheme.secondary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConfig.borderRadius / 2),
        ),
        contentPadding: const EdgeInsets.all(12),
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(KeeprIcons.arrow_back),
        closeButtonIconBuilder: (_) => const Icon(KeeprIcons.close),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: colorScheme.surfaceContainer,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConfig.borderRadius),
        ),
      ),
      appBarTheme: AppBarTheme(
        toolbarHeight: isColumnMode ? 72 : 56,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        actionsPadding: isColumnMode
            ? const EdgeInsets.symmetric(horizontal: 16.0)
            : null,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: brightness.reversed,
          statusBarBrightness: brightness,
          systemNavigationBarIconBrightness: brightness.reversed,
          systemNavigationBarColor: colorScheme.surface,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(width: 1, color: colorScheme.primary),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colorScheme.primary),
            borderRadius: BorderRadius.circular(AppConfig.borderRadius / 2),
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        strokeCap: StrokeCap.round,
        color: colorScheme.primary,
        refreshBackgroundColor: colorScheme.primaryContainer,
      ),
      snackBarTheme: isColumnMode
          ? const SnackBarThemeData(
              showCloseIcon: true,
              behavior: SnackBarBehavior.floating,
              width: VibeThemes.columnWidth * 1.5,
            )
          : const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.secondaryContainer,
          foregroundColor: colorScheme.onSecondaryContainer,
          elevation: 0,
          padding: const EdgeInsets.all(16),
          textStyle: TextStyle(fontFamily: VibePalette.fontFamily, fontSize: 16),
        ),
      ),
    );
    // Body and message text in Medium; Regular looked thin.
    TextStyle? w5(TextStyle? t) => t?.copyWith(fontWeight: FontWeight.w500);
    final tt = base.textTheme;
    return base.copyWith(
      textTheme: tt.copyWith(
        bodyLarge: w5(tt.bodyLarge),
        bodyMedium: w5(tt.bodyMedium),
        bodySmall: w5(tt.bodySmall),
        titleSmall: w5(tt.titleSmall),
        labelMedium: w5(tt.labelMedium),
        labelSmall: w5(tt.labelSmall),
      ),
    );
  }
}

extension on Brightness {
  Brightness get reversed =>
      this == Brightness.dark ? Brightness.light : Brightness.dark;
}

extension BubbleColorTheme on ThemeData {
  Color get bubbleColor => brightness == Brightness.light
      ? colorScheme.primary
      : colorScheme.primaryContainer;

  Color get onBubbleColor => brightness == Brightness.light
      ? colorScheme.onPrimary
      : colorScheme.onPrimaryContainer;

  Color get secondaryBubbleColor => HSLColor.fromColor(
    brightness == Brightness.light
        ? colorScheme.tertiary
        : colorScheme.tertiaryContainer,
  ).withSaturation(0.5).toColor();
}
