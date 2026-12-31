// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

/// Everyone's own colour, worked out from their ID: one of twelve, and the
/// same on every phone.
extension StringColor on String {
  static final _light = <String, ColorScheme>{};
  static final _dark = <String, ColorScheme>{};

  ColorScheme get colorScheme =>
      _light.putIfAbsent(this, () => _scheme(Brightness.light));

  ColorScheme get darkColorScheme =>
      _dark.putIfAbsent(this, () => _scheme(Brightness.dark));

  ColorScheme _scheme(Brightness brightness) {
    final sum = codeUnits.fold(0, (a, b) => a + b);
    return ColorScheme.fromSeed(
      seedColor: HSLColor.fromAHSL(.75, sum % 12 * 25.5, 1, .3).toColor(),
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.rainbow,
    );
  }
}
