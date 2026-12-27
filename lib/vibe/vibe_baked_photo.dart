// SPDX-License-Identifier: AGPL-3.0-or-later

// Your photo behind a chat, blurred and tinted once into one picture. Done
// anew on every frame, that work alone made big screens skip frames.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class VibeBakedPhoto extends StatefulWidget {
  /// Which photo it is.
  final String id;
  final Future<Uint8List> Function() load;
  final double blur, opacity;
  final Color tint;
  const VibeBakedPhoto({
    required this.id,
    required this.load,
    required this.blur,
    required this.opacity,
    required this.tint,
    super.key,
  });

  @override
  State<VibeBakedPhoto> createState() => VibeBakedPhotoState();
}

class VibeBakedPhotoState extends State<VibeBakedPhoto> {
  // the last one stays, so the next chat has it at once
  static ui.Image? _last;
  static String? _lastOf;
  // the photo itself, small enough to keep
  static Uint8List? _bytes;
  static String? _bytesOf;

  ui.Image? _image;
  String? _of, _want;
  Timer? _later;
  int _tries = 0;

  /// What's on screen (for the tests).
  ui.Image? get image => _image;

  @override
  void dispose() {
    _later?.cancel();
    _image?.dispose();
    super.dispose();
  }

  void _ask(Size size, double dpr) {
    if (size.isEmpty || !size.isFinite) return;
    // a blurred photo has no fine detail to lose
    final scale = widget.blur >= 1.5 ? 1.0 : math.min(dpr, 2.0);
    final w = (size.width * scale).round(), h = (size.height * scale).round();
    final want = '${widget.id}|${widget.blur}|${widget.tint}|$w|$h';
    if (want == _want) return;
    _want = want;
    _tries = 0;
    _later?.cancel();
    if (_lastOf == want) {
      _image?.dispose();
      _image = _last!.clone();
      _of = want;
      return;
    }
    // while the pane is still changing its width the old one is stretched
    _later = Timer(
      Duration(milliseconds: _image == null ? 0 : 350),
      () => _bake(want, w, h, scale),
    );
  }

  Future<void> _bake(String want, int w, int h, double scale) async {
    try {
      final id = widget.id;
      final bytes = _bytesOf == id ? _bytes! : await widget.load();
      if (bytes.length < 6 << 20) {
        _bytes = bytes;
        _bytesOf = id;
      }
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(bytes),
        // no bigger than it's shown
        getTargetSize: (iw, ih) {
          final k = math.min(1.0, math.max(w / iw, h / ih));
          return ui.TargetImageSize(
            width: math.max(1, (iw * k).round()),
            height: math.max(1, (ih * k).round()),
          );
        },
      );
      final src = (await codec.getNextFrame()).image;
      codec.dispose();
      if (!mounted || want != _want) return src.dispose();
      final box = Offset.zero & Size(w.toDouble(), h.toDouble());
      final k = math.max(w / src.width, h / src.height);
      final sigma = widget.blur * scale;
      final rec = ui.PictureRecorder();
      Canvas(rec, box)
        ..drawImageRect(
          src,
          Offset.zero & Size(src.width.toDouble(), src.height.toDouble()),
          // a little bigger, so the blur has no soft edge
          Rect.fromCenter(
            center: box.center,
            width: src.width * k,
            height: src.height * k,
          ).inflate(sigma * 2),
          Paint()
            ..filterQuality = FilterQuality.medium
            ..imageFilter = sigma <= 0
                ? null
                : ui.ImageFilter.blur(
                    sigmaX: sigma,
                    sigmaY: sigma,
                    tileMode: ui.TileMode.clamp,
                  ),
        )
        ..drawRect(
          box,
          Paint()
            ..color = widget.tint
            ..blendMode = BlendMode.color,
        );
      final picture = rec.endRecording();
      final done = await picture.toImage(w, h);
      picture.dispose();
      src.dispose();
      if (!mounted || want != _want) return done.dispose();
      _last?.dispose();
      _last = done.clone();
      _lastOf = want;
      setState(() {
        _image?.dispose();
        _image = done;
        _of = want;
      });
    } catch (_) {
      // no connection, or not a picture: a few more tries
      if (!mounted || want != _want || _tries >= 5) return;
      _later = Timer(
        Duration(seconds: 2 << _tries++),
        () => _bake(want, w, h, scale),
      );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _ask(box.biggest, MediaQuery.devicePixelRatioOf(context));
      final image = _image;
      if (image == null) return const SizedBox.expand();
      return SizedBox.expand(
        child: RawImage(
          key: ValueKey(_of),
          image: image,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.low,
          // drawn that faint, without a layer of its own
          opacity: AlwaysStoppedAnimation(widget.opacity.clamp(0.0, 1.0)),
        ),
      );
    },
  );
}
