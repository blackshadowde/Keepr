// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_swipe.dart' show VibeNoBackSwipe;

/// How lists scroll everywhere in Keepr. A finger or a trackpad drags them;
/// a mouse doesn't, so text can be selected with it.
class CustomScrollBehavior extends MaterialScrollBehavior {
  static const _drags = {PointerDeviceKind.touch, PointerDeviceKind.trackpad};

  @override
  Set<PointerDeviceKind> get dragDevices => _drags;

  // iOS-like rubber-band scrolling everywhere.
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  // No Android glow / stretch on top of the bounce. And a list that scrolls
  // sideways (picked files, themes, emoji rows) keeps the finger: swiping
  // through it never closes the page it's on.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => axisDirectionToAxis(details.direction) == Axis.horizontal
      ? VibeNoBackSwipe(child: child)
      : child;
}
