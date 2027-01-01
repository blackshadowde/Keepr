// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/utils/client_download_content_extension.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_status.dart';

/// A living portrait: your picture drawn in small moving letters on black.
/// You choose it after picking a picture; it shows on your profile page and
/// your card (small pictures stay the photo). The choice and where your eyes
/// are go out with your encrypted status.
class VibePortraitInfo {
  final bool on;

  /// Eye centres, 0 to 1 across and down the square picture.
  final List<Offset> eyes;

  /// Eye size, as a part of the picture's width.
  final double r;

  const VibePortraitInfo({this.on = false, this.eyes = const [], this.r = .055});

  factory VibePortraitInfo.fromJson(Object? j) {
    if (j is! Map) return const VibePortraitInfo();
    final e = j['eyes'];
    final eyes = <Offset>[];
    if (e is List) {
      for (var i = 0; i + 1 < e.length; i += 2) {
        final x = e[i], y = e[i + 1];
        if (x is num && y is num) eyes.add(Offset(x.toDouble(), y.toDouble()));
      }
    }
    final r = j['r'];
    return VibePortraitInfo(
      on: j['on'] == true,
      eyes: eyes,
      r: r is num ? r.toDouble() : .055,
    );
  }

  Map<String, Object?> toJson() => {
    'on': on,
    if (eyes.isNotEmpty) 'eyes': [for (final o in eyes) ...[o.dx, o.dy]],
    if (eyes.isNotEmpty) 'r': r,
  };
}

abstract class VibePortrait {
  static const _key = 'chat.keepr.portrait';

  /// Bumped when your own choice changes, so your pages redraw.
  static final changes = ValueNotifier<int>(0);

  /// Your own choice, kept on this phone.
  static VibePortraitInfo get mine {
    try {
      return VibePortraitInfo.fromJson(
        jsonDecode(AppSettings.store.getString(_key) ?? 'null'),
      );
    } catch (_) {
      return const VibePortraitInfo();
    }
  }

  /// [userId]'s choice, from their encrypted status.
  static VibePortraitInfo of(Room room, String userId) {
    if (userId == room.client.userID) return mine;
    return VibePortraitInfo.fromJson(VibeStatus.of(room, userId)?.portrait);
  }

  /// Saves your choice and sends it with your status.
  static Future<void> setMine(Client client, VibePortraitInfo p) async {
    await AppSettings.store.setString(_key, jsonEncode(p.toJson()));
    changes.value++;
    try {
      await VibeStatus.publish(
        client,
        VibeStatus.mine(client) ?? const VibeStatus(),
      );
    } catch (e) {
      Logs().d('Keepr: could not send the portrait choice', e);
    }
  }

  /// Where the eyes are in [bytes] (a square picture), found on the phone
  /// with Android's own face finder. Null when there's no face.
  static Future<VibePortraitInfo?> findEyes(Uint8List bytes) async {
    if (!PlatformInfos.isAndroid) return null;
    try {
      final r = await const MethodChannel(
        'vibe/system',
      ).invokeMethod<List<Object?>>('findEyes', {'bytes': bytes});
      if (r == null || r.length < 5) return null;
      final v = [for (final x in r) (x as num).toDouble()];
      return VibePortraitInfo(
        on: true,
        eyes: [Offset(v[0], v[1]), Offset(v[2], v[3])],
        r: v[4],
      );
    } catch (_) {
      return null;
    }
  }
}

/// Pages with a living portrait stay black, in the app's own type.
class VibePortraitTheme extends StatelessWidget {
  final bool on;
  final Widget child;
  const VibePortraitTheme({required this.on, required this.child, super.key});

  /// The page under a living portrait.
  static const page = Color(0xFF09090B);

  static ThemeData black(BuildContext context) {
    final t = VibeThemes.buildTheme(context, Brightness.dark);
    // black, white and greys whatever the app's theme is
    const ink = Color(0xFFF2F2F4), quiet = Color(0xFF9D9DA6);
    final cs = t.colorScheme.copyWith(
      primary: ink,
      onPrimary: const Color(0xFF09090B),
      primaryContainer: const Color(0xFF2A2A31),
      onPrimaryContainer: ink,
      secondary: quiet,
      onSecondary: const Color(0xFF09090B),
      secondaryContainer: const Color(0xFF1C1C21),
      onSecondaryContainer: ink,
      tertiary: ink,
      onTertiary: const Color(0xFF09090B),
      tertiaryContainer: const Color(0xFF2A2A31),
      onTertiaryContainer: ink,
      onSurface: ink,
      onSurfaceVariant: quiet,
      outline: const Color(0xFF6B6B74),
      outlineVariant: const Color(0xFF2A2A31),
      surface: page,
      surfaceContainerLowest: const Color(0xFF060607),
      surfaceContainerLow: const Color(0xFF0F0F12),
      surfaceContainer: const Color(0xFF141418),
      surfaceContainerHigh: const Color(0xFF1C1C21),
      surfaceContainerHighest: const Color(0xFF24242A),
    );
    return t.copyWith(
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      canvasColor: cs.surface,
      // the page is its own plain black, without the theme's light
      extensions: [
        ...t.extensions.values.where((e) => e is! VibeLight),
        VibeLight.off,
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      // it paints its own page: under a light theme the light words would be
      // on a light one
      on
          ? Theme(
              data: black(context),
              child: VibePageLight(child: child),
            )
          : child;
}

/// Where a living portrait will be, until its photo is here.
class VibePortraitWait extends StatelessWidget {
  const VibePortraitWait({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Color(0xFF0F0F12),
      borderRadius: BorderRadius.all(Radius.circular(36)),
    ),
    child: SizedBox.expand(),
  );
}

/// The portrait itself: letters rain down and settle into the picture, each
/// column in its own time; then it breathes in slow waves with a drop
/// running down now and then. A few letters always flicker, a finger scatters them (they spring
/// back) and the eyes look towards it. A tap plays it again.
class VibeLivingPortrait extends StatefulWidget {
  final Uint8List? bytes;
  final Uri? uri;
  final Client? client;
  final VibePortraitInfo info;
  const VibeLivingPortrait({
    this.bytes,
    this.uri,
    this.client,
    this.info = const VibePortraitInfo(),
    super.key,
  });

  @override
  State<VibeLivingPortrait> createState() => _VibeLivingPortraitState();
}

const _ramp = " .'`,:;-~+=ri!lcvxzsotjyunfJCLYXZUQOdbpqkhaw#mGSMWB8&%@";
const _cols = 84, _sub = 4;
final _rows = (_cols * .6).floor();

class _VibeLivingPortraitState extends State<VibeLivingPortrait>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = ValueNotifier<int>(0);
  final _rnd = math.Random();

  // what the photo looks like, a little finer than the letters
  Float32List? _hl;
  late final int _hw = _cols * _sub, _hh = _rows * _sub;
  double _lo = 0, _hi = 1, _dh = 1;

  // per letter
  final _target = Int16List(_cols * _rows);
  final _mask = Float32List(_cols * _rows);
  final _dx = Float32List(_cols * _rows), _dy = Float32List(_cols * _rows);
  final _vx = Float32List(_cols * _rows), _vy = Float32List(_cols * _rows);
  final _glow = Float32List(_cols * _rows), _eyeW = Float32List(_cols * _rows);
  final _tw = Int8List(_cols * _rows);

  ui.Image? _atlas;
  Size _atlasFor = Size.zero;
  double _atlasDpr = 0;
  Size _size = Size.zero;
  Duration _now = Duration.zero, _start = Duration.zero;
  Offset? _ptr, _down;
  double _moved = 0, _gx = 0, _gy = 0;
  bool _still = false;

  // the rain, per column: when it starts, how fast it falls (rows a second),
  // from how high, and the odd drop later on
  final _late = Float32List(_cols), _fall = Float32List(_cols);
  final _high = Float32List(_cols);
  final _dropAt = Float32List(_cols), _dropV = Float32List(_cols);
  final _dropGap = Float32List(_cols);

  // neighbours fall close together, so the front is a soft wave with
  // stragglers, never a straight line
  void _newRain() {
    final a = _rnd.nextDouble() * 6.28, b = _rnd.nextDouble() * 6.28;
    for (var k = 0; k < _cols; k++) {
      final wave =
          .5 + .28 * math.sin(k * .13 + a) + .22 * math.sin(k * .31 + b);
      _late[k] = .6 * wave + .35 * _rnd.nextDouble() - .15;
      _fall[k] = 30 + 26 * _rnd.nextDouble();
      _high[k] = 5 + 11 * _rnd.nextDouble();
      _dropV[k] = 9 + 13 * _rnd.nextDouble();
      _dropGap[k] = _rows * (2.2 + 3.2 * _rnd.nextDouble());
      _dropAt[k] = _rnd.nextDouble() * _dropGap[k];
    }
  }

  Float32List? _rst, _rect;
  Int32List? _colors;

  @override
  void initState() {
    super.initState();
    _newRain();
    _load();
    _ticker.start();
  }

  @override
  void didUpdateWidget(VibeLivingPortrait old) {
    super.didUpdateWidget(old);
    if (old.bytes != widget.bytes || old.uri != widget.uri) {
      _load();
    } else if (old.info.eyes != widget.info.eyes) {
      _eyesFor();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _atlas?.dispose();
    _frame.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uri = widget.uri, client = widget.client;
      final bytes =
          widget.bytes ??
          (uri != null && client != null
              ? await client.downloadMxcCached(
                  uri,
                  width: 512,
                  height: 512,
                  isThumbnail: true,
                )
              : null);
      if (bytes == null) return;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _hw,
        targetHeight: _hh,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      if (data == null || !mounted) return;
      _sample(data);
      _start = _now;
    } catch (e) {
      Logs().d('Keepr: could not draw the living portrait', e);
    }
  }

  static double _pc(List<double> a, double f) {
    final s = [...a]..sort();
    return s[(s.length * f).floor().clamp(0, s.length - 1)];
  }

  // The photo becomes levels: brightness plus fine detail, kept to where
  // the person is, so a dark face on a soft background still stands out.
  void _sample(ByteData data) {
    final raw = Float32List(_hw * _hh);
    for (var i = 0; i < raw.length; i++) {
      final r = data.getUint8(i * 4), g = data.getUint8(i * 4 + 1);
      final b = data.getUint8(i * 4 + 2);
      raw[i] = (r * .299 + g * .587 + b * .114) / 255;
    }
    // softened a little, so grain doesn't count as detail
    final hl = Float32List(_hw * _hh);
    for (var y = 0; y < _hh; y++) {
      for (var x = 0; x < _hw; x++) {
        var s = 0.0, n = 0;
        for (var j = -1; j <= 1; j++) {
          for (var i = -1; i <= 1; i++) {
            final xx = x + i, yy = y + j;
            if (xx >= 0 && xx < _hw && yy >= 0 && yy < _hh) {
              s += raw[yy * _hw + xx];
              n++;
            }
          }
        }
        hl[y * _hw + x] = s / n;
      }
    }
    _hl = hl;
    final n = _cols * _rows;
    final l = List<double>.filled(n, 0), d = List<double>.filled(n, 0);
    for (var r = 0; r < _rows; r++) {
      for (var k = 0; k < _cols; k++) {
        final st = _stats(k, r, 0, 0);
        l[r * _cols + k] = st.$1;
        d[r * _cols + k] = st.$2;
      }
    }
    _lo = _pc(l, .02);
    _hi = _pc(l, .99);
    _dh = math.max(_pc(d, .96), 1e-4);
    final m = List<double>.filled(n, 0);
    for (var r = 0; r < _rows; r++) {
      for (var k = 0; k < _cols; k++) {
        var s = 0.0, c = 0;
        for (var j = -3; j <= 3; j++) {
          for (var i = -3; i <= 3; i++) {
            final y = r + j, z = k + i;
            if (y >= 0 && y < _rows && z >= 0 && z < _cols) {
              s += d[y * _cols + z];
              c++;
            }
          }
        }
        m[r * _cols + k] = s / c;
      }
    }
    final mh = math.max(_pc(m, .9), 1e-4);
    for (var i = 0; i < n; i++) {
      final t = ((m[i] / mh - .28) / .42).clamp(0.0, 1.0);
      _mask[i] = t * t * (3 - 2 * t);
      _target[i] = _level(l[i], d[i], _mask[i]);
    }
    _eyesFor();
  }

  (double, double) _stats(int k, int r, double ox, double oy) {
    final hl = _hl!;
    var m = 0.0, q = 0.0;
    for (var j = 0; j < _sub; j++) {
      for (var i = 0; i < _sub; i++) {
        final x = (k * _sub + i + ox).round().clamp(0, _hw - 1);
        final y = (r * _sub + j + oy).round().clamp(0, _hh - 1);
        final v = hl[y * _hw + x];
        m += v;
        q += v * v;
      }
    }
    m /= _sub * _sub;
    return (m, math.sqrt(math.max(0, q / (_sub * _sub) - m * m)));
  }

  int _level(double mean, double sd, double mask) {
    final l = ((mean - _lo) / (_hi - _lo == 0 ? 1 : _hi - _lo)).clamp(0.0, 1.0);
    final d = (sd / _dh).clamp(0.0, 1.0);
    var v = mask * math.min(1.0, .55 * l + .8 * math.pow(d, .8)) +
        (1 - mask) * .12 * l;
    if (v < .07) v = 0;
    return (math.pow(v, .9) * (_ramp.length - 1)).round();
  }

  // letters over an eye shift to look where the finger is
  void _eyesFor() {
    final eyes = widget.info.eyes, er = widget.info.r;
    for (var r = 0; r < _rows; r++) {
      for (var k = 0; k < _cols; k++) {
        var w = 0.0;
        for (final e in eyes) {
          final dist = math.sqrt(
                math.pow((k + .5) / _cols - e.dx, 2) +
                    math.pow((r + .5) / _rows - e.dy, 2),
              ) /
              er;
          if (dist < 1) w = math.max(w, math.pow(1 - dist, .6).toDouble());
        }
        _eyeW[r * _cols + k] = w;
      }
    }
  }

  void _tick(Duration now) {
    _now = now;
    if (_hl == null) return;
    final e = (now - _start).inMicroseconds / 1e6;
    final W = _size.width, H = _size.height;
    if (W == 0) return;
    final cw = W / _cols, ch = cw / .6;
    // eyes follow the finger; with no finger they look around slowly
    var tx = math.sin(e * .45) * .5, ty = math.cos(e * .31) * .25;
    final p = _ptr;
    if (p != null) {
      final eye = widget.info.eyes.isEmpty
          ? const Offset(.5, .45)
          : Offset(
              widget.info.eyes.map((o) => o.dx).reduce((a, b) => a + b) /
                  widget.info.eyes.length,
              widget.info.eyes.map((o) => o.dy).reduce((a, b) => a + b) /
                  widget.info.eyes.length,
            );
      tx = (p.dx / W - eye.dx) / .42;
      ty = (p.dy / H - eye.dy) / .42;
      final len = math.sqrt(tx * tx + ty * ty);
      if (len > 1) {
        tx /= len;
        ty /= len;
      }
    }
    _gx += (tx - _gx) * .14;
    _gy += (ty - _gy) * .14;
    final reach = widget.info.r * _cols * _sub * .5;
    final rr = W * .12, top = (H - _rows * ch) / 2;
    for (var i = 0; i < _cols * _rows; i++) {
      final k = i % _cols, r = i ~/ _cols;
      if (_eyeW[i] > 0) {
        final st = _stats(k, r, -_gx * reach * _eyeW[i], -_gy * reach * _eyeW[i]);
        _target[i] = _level(st.$1, st.$2, _mask[i]);
      }
      // a finger pushes nearby letters away; they spring back
      if (p != null) {
        final px = (k + .5) * cw + _dx[i], py = top + (r + .5) * ch + _dy[i];
        final ax = px - p.dx, ay = py - p.dy;
        final dd = math.sqrt(ax * ax + ay * ay);
        if (dd < rr) {
          final f = math.pow(1 - dd / rr, 2).toDouble() * 2.4;
          _vx[i] += ax / (dd == 0 ? 1 : dd) * f;
          _vy[i] += ay / (dd == 0 ? 1 : dd) * f;
          _glow[i] = 1;
          if (_rnd.nextDouble() < .25) _tw[i] = 6;
        }
      }
      _vx[i] = (_vx[i] - _dx[i] * .09) * .8;
      _vy[i] = (_vy[i] - _dy[i] * .09) * .8;
      _dx[i] += _vx[i];
      _dy[i] += _vy[i];
      _glow[i] *= .94;
    }
    _frame.value++;
  }

  Future<void> _makeAtlas(Size cell, double dpr) async {
    _atlasFor = cell;
    _atlasDpr = dpr;
    final w = (cell.width * dpr).ceil(), h = (cell.height * dpr).ceil();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var i = 0; i < _ramp.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: _ramp[i],
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: cell.height * .9 * dpr,
            height: 1,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFF4F1EA),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(i * w + (w - tp.width) / 2, (h - tp.height) / 2));
    }
    final img = await rec.endRecording().toImage(w * _ramp.length, h);
    if (!mounted) {
      img.dispose();
      return;
    }
    _atlas?.dispose();
    _atlas = img;
  }

  void _paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    final atlas = _atlas;
    if (atlas == null || _hl == null) return;
    final n = _cols * _rows, last = _ramp.length - 1;
    final cw = size.width / _cols, ch = cw / .6, top = (size.height - _rows * ch) / 2;
    final aw = atlas.width / _ramp.length, ah = atlas.height.toDouble();
    final rst = _rst ??= Float32List(n * 4);
    final rect = _rect ??= Float32List(n * 4);
    final colors = _colors ??= Int32List(n);
    final e = (_now - _start).inMicroseconds / 1e6;
    final scale = 1 / _atlasDpr;
    for (var i = 0; i < n; i++) {
      final k = i % _cols, r = i ~/ _cols;
      var lv = _target[i];
      var y = 0.0, x = 0.0, shine = 0.0, show = 1.0;
      if (!_still) {
        // how long ago this column's rain reached this letter's place
        final age = e - _late[k] - r / _fall[k];
        if (age < 0) {
          lv = 0;
        } else if (lv == 0) {
          // nothing to land here: the drop passes by, faintly
          if (age < .2) {
            lv = 6 + _rnd.nextInt(last - 6);
            show = .4 * (1 - age / .2);
          }
        } else if (age < .62) {
          // falling the last stretch, slowing as it lands; it changes on
          // the way and is brightest while it moves
          final u = 1 - age / .62;
          y = -_high[k] * ch * u * u;
          show = math.min(1.0, age * 9);
          shine = .55 * u;
          if (u > .3) lv = 8 + _rnd.nextInt(last - 8);
        } else {
          // settled: a tiny give after landing, then slow waves
          final a = age - .62;
          if (a < .7) y = ch * .55 * math.exp(-6 * a) * math.sin(13 * a);
          final calm = math.min(1.0, a / 1.5);
          y += ch * .2 * calm *
              math.sin(k * .15 - e * 1.25 + math.sin(r * .1 + e * .5));
          x = cw * .2 * calm * math.sin(r * .19 + e * .95 + k * .04);
          // a drop running down its column: bright at its head, fading up
          final head = (_dropAt[k] + e * _dropV[k]) % _dropGap[k] - 4;
          final d = head - r;
          if (d >= 0 && d < 9) {
            final g = (1 - d / 9) * (1 - d / 9);
            shine = .5 * g * calm;
            y += ch * .4 * g * calm;
            if (d < 1 && _tw[i] == 0) _tw[i] = 3;
          }
          if (_tw[i] > 0) {
            _tw[i]--;
            lv = (lv + _rnd.nextInt(5) - 2).clamp(0, last);
          } else if (_rnd.nextDouble() < .003) {
            _tw[i] = 4;
          }
        }
      }
      final a = lv <= 0
          ? 0.0
          : math.min(1.0, .22 + .78 * lv / last + shine + _glow[i] * .5) * show;
      rst[i * 4] = scale;
      rst[i * 4 + 1] = 0;
      rst[i * 4 + 2] = k * cw + _dx[i] + x;
      rst[i * 4 + 3] = top + r * ch + _dy[i] + y;
      rect[i * 4] = lv * aw;
      rect[i * 4 + 1] = 0;
      rect[i * 4 + 2] = lv * aw + aw;
      rect[i * 4 + 3] = ah;
      colors[i] = ((a * 255).round() << 24) | 0xFFFFFF;
    }
    canvas.drawRawAtlas(atlas, rst, rect, colors, BlendMode.modulate, null, Paint());
  }

  @override
  Widget build(BuildContext context) {
    _still = MediaQuery.disableAnimationsOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        final cw = _size.width / _cols, cell = Size(cw, cw / .6);
        if (_size.width > 0 && (cell != _atlasFor || dpr != _atlasDpr)) {
          _makeAtlas(cell, dpr);
        }
        // a finger on the portrait plays with it: the page doesn't scroll
        // and the pane doesn't close from here
        return RawGestureDetector(
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
          },
          child: Listener(
          onPointerDown: (e) {
            _ptr = e.localPosition;
            _down = e.localPosition;
            _moved = 0;
          },
          onPointerMove: (e) {
            final p = _ptr;
            if (p != null) _moved += (e.localPosition - p).distance;
            _ptr = e.localPosition;
          },
          onPointerUp: (_) {
            // a tap (no drag) plays it again from the top
            if (_down != null && _moved < 8) {
              _newRain();
              _start = _now;
            }
            _down = null;
            _ptr = null;
          },
          onPointerCancel: (_) {
            _down = null;
            _ptr = null;
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: _size,
              painter: _PortraitPainter(this),
            ),
          ),
          ),
        );
      },
    );
  }
}

class _PortraitPainter extends CustomPainter {
  final _VibeLivingPortraitState state;
  _PortraitPainter(this.state) : super(repaint: state._frame);

  @override
  void paint(Canvas canvas, Size size) => state._paint(canvas, size);

  @override
  bool shouldRepaint(_PortraitPainter old) => false;
}

/// After cropping a new picture: Photo or Living portrait, with a preview.
/// Returns the choice (on: false for Photo), or null when cancelled.
abstract class VibePortraitPick {
  /// [living] is what it is now (today's account when left out).
  static Future<VibePortraitInfo?> show(
    BuildContext context,
    Uint8List bytes, {
    bool? living,
  }) =>
      Navigator.of(context).push<VibePortraitInfo>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _Pick(bytes, living ?? VibePortrait.mine.on),
        ),
      );
}

class _Pick extends StatefulWidget {
  final Uint8List bytes;
  final bool living;
  const _Pick(this.bytes, this.living);

  @override
  State<_Pick> createState() => _PickState();
}

class _PickState extends State<_Pick> {
  late bool _living = widget.living;
  VibePortraitInfo _eyes = const VibePortraitInfo(on: true);

  @override
  void initState() {
    super.initState();
    VibePortrait.findEyes(widget.bytes).then((e) {
      if (e != null && mounted) setState(() => _eyes = e);
    });
  }

  @override
  Widget build(BuildContext context) => VibePortraitTheme(
    on: _living,
    child: Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        Widget seg(String label, bool living) {
          final on = _living == living;
          return Expanded(
            child: Material(
              color: on ? cs.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(19),
              child: InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: () => setState(() => _living = living),
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: on ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          color: cs.surface,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(KeeprIcons.close),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Your picture',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(36),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 400),
                        child: _living
                            ? VibeLivingPortrait(
                                key: const ValueKey('living'),
                                bytes: widget.bytes,
                                info: _eyes,
                              )
                            : Image.memory(
                                widget.bytes,
                                key: const ValueKey('photo'),
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        seg('Photo', false),
                        const SizedBox(width: 6),
                        seg('Living portrait', true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _living
                        ? 'Your photo, drawn in moving letters, on your profile '
                              'and your card. Small pictures in chats stay your '
                              'photo.'
                        : 'Your photo, as it is, everywhere.',
                    style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => Navigator.of(context).pop(
                      _living ? _eyes : const VibePortraitInfo(),
                    ),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
