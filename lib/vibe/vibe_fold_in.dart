// SPDX-License-Identifier: AGPL-3.0-or-later


import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Messages curve away a little as they slide up under the chat's island,
/// as if the chat rolled over the island's edge into it. The bend follows
/// the screen, not each message, so a card made of several messages keeps
/// one smooth edge. Only its layer changes while scrolling; the message
/// itself isn't drawn again.
class VibeFoldIn extends SingleChildRenderObjectWidget {
  /// Off on wide screens (no island) and with reduced motion.
  final bool on;
  const VibeFoldIn({required this.on, super.child, super.key});

  // the island's lower edge, on the screen
  static double _edge(BuildContext context) =>
      MediaQueryData.fromView(View.of(context)).padding.top + kToolbarHeight;

  // the middle of the screen, which the bend narrows towards
  static double _mid(BuildContext context) =>
      MediaQueryData.fromView(View.of(context)).size.width / 2;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFoldIn(
    on && !MediaQuery.disableAnimationsOf(context)
        ? Scrollable.maybeOf(context)?.position
        : null,
    _edge(context),
    _mid(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderFoldIn r) {
    r
      ..position = on && !MediaQuery.disableAnimationsOf(context)
          ? Scrollable.maybeOf(context)?.position
          : null
      ..edge = _edge(context)
      ..mid = _mid(context)
      // the list was rebuilt (a new message pushes the others up)
      ..refresh();
  }
}

class _RenderFoldIn extends RenderProxyBox {
  _RenderFoldIn(this._position, this._edge, this._mid);

  ScrollPosition? _position;
  double _edge, _mid;
  Matrix4 _now = Matrix4.identity();

  set position(ScrollPosition? p) {
    if (p == _position) return;
    if (attached) _position?.removeListener(refresh);
    _position = p;
    if (attached) _position?.addListener(refresh);
  }

  set edge(double e) => _edge = e;
  set mid(double m) => _mid = m;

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

  // the bend starts this far below the island and is fullest at its edge
  static const _zone = 140.0;

  // how much of the bend a point at screen height [y] gets, 0 to 1
  double _t(double y) => ((_edge + _zone - y) / _zone).clamp(0.0, 1.0);

  // how wide a line at [y] is drawn: narrower near the island
  double _wide(double y) {
    final t = _t(y);
    return 1 - 0.07 * t * t;
  }

  // where a line at [y] is drawn: lines bunch up near the island (the
  // spacing shrinks smoothly to 70%), and it's the same for every message,
  // so neighbours meet exactly
  double _y(double y) {
    const a = 0.3;
    final top = _edge + _zone;
    if (y >= top) return y;
    if (y >= _edge) {
      final t = (top - y) / _zone;
      return y + a * _zone * t * t * t / 3;
    }
    return _edge + a * _zone / 3 - (1 - a) * (_edge - y);
  }

  Matrix4 _fold() {
    if (_position == null || !hasSize) return Matrix4.identity();
    final h = size.height;
    if (h <= 0) return Matrix4.identity();
    final at = localToGlobal(Offset.zero);
    final top = at.dy, bottom = at.dy + h;
    if (top >= _edge + _zone) return Matrix4.identity();
    // a perspective that takes the message's top and bottom edges to where
    // the bend puts them: as wide as the screen's bend there, at its height
    final sT = _wide(top), sB = _wide(bottom);
    final p = (sT / sB - 1) / h;
    final c = _mid - at.dx; // the screen's middle, in the message's own terms
    final yT = _y(top) - top, yB = _y(bottom) - top;
    final e = (yB * (p * h + 1) - yT) / h;
    return Matrix4.identity()
      ..setEntry(0, 0, sT)
      ..setEntry(0, 1, p * c)
      ..setEntry(0, 3, c * (1 - sT))
      ..setEntry(1, 1, e)
      ..setEntry(1, 3, yT)
      ..setEntry(3, 1, p);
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
