// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

/// A spring that can be sent somewhere else at any moment: it goes on from
/// where it is, as fast as it was going.
class VibeSpring {
  double x, v = 0, to;
  double _k, _c;
  VibeSpring(double k, double damping, [double at = 0])
    : x = at,
      to = at,
      _k = k,
      _c = 2 * damping * math.sqrt(k);

  void tune(double k, [double damping = 1]) {
    _k = k;
    _c = 2 * damping * math.sqrt(k);
  }

  void step(double h) {
    v += (_k * (to - x) - _c * v) * h;
    x += v * h;
  }

  void jump(double at) {
    x = to = at;
    v = 0;
  }

  bool get still => (to - x).abs() < .0008 && v.abs() < .005;
}

/// 0 before [a], 1 after [b], smoothly between.
double vibeEase(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}
