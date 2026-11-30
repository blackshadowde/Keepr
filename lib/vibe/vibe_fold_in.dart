// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A message tips back a little as it slides up under the chat's island, as
/// if it rolled over the island's edge into it. Only its layer turns while
/// scrolling; the message itself isn't drawn again.
class VibeFoldIn extends SingleChildRenderObjectWidget {
  /// Off on wide screens (no island) and with reduced motion.
  final bool on;
  const VibeFoldIn({required this.on, super.child, super.key});

  // the island's lower edge, on the screen
  static double _edge(BuildContext context) =>
      MediaQueryData.fromView(View.of(context)).padding.top + kToolbarHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFoldIn(
    on && !MediaQuery.disableAnimationsOf(context)
        ? Scrollable.maybeOf(context)?.position
        : null,
    _edge(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderFoldIn r) {
    r
      ..position = on && !MediaQuery.disableAnimationsOf(context)
          ? Scrollable.maybeOf(context)?.position
          : null
      ..edge = _edge(context)
      // the list was rebuilt (a new message pushes the others up)
      ..refresh();
  }
}

class _RenderFoldIn extends RenderProxyBox {
  _RenderFoldIn(this._position, this._edge);

  ScrollPosition? _position;
  double _edge;
  Matrix4 _now = Matrix4.identity();

  set position(ScrollPosition? p) {
    if (p == _position) return;
    if (attached) _position?.removeListener(refresh);
    _position = p;
    if (attached) _position?.addListener(refresh);
  }

  set edge(double e) => _edge = e;

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(refresh);
  }

  @override
  void detach() {
    _position?.removeListener(refresh);
    super.detach();
  }

  /// Work out the turn again when this frame is drawn (after layout, so the
  /// message's place on the screen is the new one).
  void refresh() {
    if (attached) markNeedsCompositedLayerUpdate();
  }

  Matrix4 _fold() {
    if (_position == null || !hasSize) return Matrix4.identity();
    final h = size.height;
    if (h <= 0) return Matrix4.identity();
    final top = localToGlobal(Offset.zero).dy;
    // starts 90 px below the island and is all the way over at its edge;
    // tall messages go by their upper part
    const zone = 90.0;
    final ref = top + math.min(h, 120) / 2;
    final t = ((_edge + zone - ref) / zone).clamp(0.0, 1.0);
    if (t == 0) return Matrix4.identity();
    // turns about its lower edge: the top leans away, a little smaller
    final turn = -0.22 * t * math.min(1.0, 140 / h);
    final shrink = 1 - 0.04 * t;
    final cx = size.width / 2;
    return Matrix4.translationValues(cx, h, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, 0.0012))
      ..multiply(Matrix4.rotationX(turn))
      ..multiply(Matrix4.diagonal3Values(shrink, shrink, 1))
      ..multiply(Matrix4.translationValues(-cx, -h, 0));
  }

  @override
  OffsetLayer updateCompositedLayer({
    required covariant TransformLayer? oldLayer,
  }) {
    final layer = oldLayer ?? TransformLayer();
    _now = _fold();
    layer.transform = _now;
    return layer;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_now);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _now,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );
}
