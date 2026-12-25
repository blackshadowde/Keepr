// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:matrix/matrix.dart';

import 'package:vibe/utils/platform_infos.dart';

/// Keeps the phone cool in a video call. Most of the heat comes from
/// encoding your camera, which many phones do on the processor: so the
/// picture is 540p at 24 frames a second and sent once, not in three sizes,
/// and when the phone says it's getting warm, it's sent smaller and slower
/// until it has cooled down.
class CallCooler {
  static const _channel = MethodChannel('vibe/system');

  static const _encoding = lk.VideoEncoding(
    maxBitrate: 900 * 1000,
    maxFramerate: 24,
  );

  static const camera = lk.CameraCaptureOptions(
    maxFrameRate: 24,
    params: lk.VideoParameters(
      dimensions: lk.VideoDimensionsPresets.h540_169,
      encoding: _encoding,
    ),
  );

  /// Between two people everyone gets the same picture, so one size does.
  /// In a group a second, small one is sent for the little tiles.
  static lk.VideoPublishOptions publish({required bool group}) =>
      lk.VideoPublishOptions(
        videoEncoding: _encoding,
        simulcast: group,
        videoSimulcastLayers: group
            ? const [lk.VideoParametersPresets.h180_169]
            : const [],
      );

  final lk.Room? Function() room;
  CallCooler(this.room);

  Timer? _timer;
  int _step = 0;

  void start() {
    if (!PlatformInfos.isAndroid || _timer != null) return;
    _screen(true);
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _look());
  }

  void stop() {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    _screen(false);
  }

  // a call needs no 120 redraws a second
  void _screen(bool on) =>
      _channel.invokeMethod('callScreen', {'on': on}).catchError((_) => null);

  Future<void> _look() async {
    try {
      // Android's own scale: 1 light, 2 moderate, 3 severe and up
      final heat = await _channel.invokeMethod<int>('thermal') ?? 0;
      final step = heat >= 3
          ? 2
          : heat == 2
          ? 1
          // back up only once it has really cooled down
          : heat == 1 && _step > 0
          ? 1
          : 0;
      final changed = step != _step;
      _step = step;
      // again while warm: a camera turned back on starts at full size
      if (changed || step > 0) await _apply(step);
    } catch (e) {
      Logs().d('Keepr: could not read how warm the phone is', e);
    }
  }

  Future<void> _apply(int step) async {
    final me = room()?.localParticipant;
    if (me == null) return;
    final (scale, rate, bits) = switch (step) {
      2 => (2.5, 10, 220 * 1000),
      1 => (1.5, 15, 450 * 1000),
      _ => (1.0, 24, 900 * 1000),
    };
    for (final p in me.videoTrackPublications) {
      if (p.isScreenShare) continue;
      final sender = p.track?.sender;
      if (sender == null) continue;
      final params = sender.parameters;
      final list = params.encodings;
      if (list == null || list.isEmpty) continue;
      // the biggest size is the last one
      final top = list.last;
      if (top.maxFramerate == rate && top.maxBitrate == bits) continue;
      top
        ..scaleResolutionDownBy = scale
        ..maxFramerate = rate
        ..maxBitrate = bits;
      await sender.setParameters(params);
    }
  }
}
