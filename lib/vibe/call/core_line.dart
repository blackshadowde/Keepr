// SPDX-License-Identifier: AGPL-3.0-or-later

// The sound and picture of a call. They go over LiveKit, locked with keys the
// call server never sees. The rest of a call (who's in it, whose phone rings)
// is in core_talk.dart.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:livekit_client/livekit_client.dart' as lk;

import 'package:vibe/vibe/screens/call/call_cooler.dart';

/// Someone (one device) in the call, as you hear and see them.
@immutable
class CoreVoice {
  /// `person:device`, the same as their seat.
  final String seat;
  final bool speaking;
  final bool mic;

  /// Their camera and their shared screen, for [CoreLine.view].
  final Object? camera, screen;
  const CoreVoice({
    required this.seat,
    this.speaking = false,
    this.mic = true,
    this.camera,
    this.screen,
  });
}

/// A call's sound and picture. [LiveKitLine] is the real one.
abstract class CoreLine extends ChangeNotifier {
  Future<void> open({required bool group});

  /// The key for someone's sound and picture; [own]: for yours.
  Future<void> key(
    Uint8List key,
    int index,
    String seat, {
    bool own = false,
  });

  Future<void> connect(
    String url,
    String pass, {
    required bool camera,
  });

  /// You, once connected.
  CoreVoice? get me;
  Map<String, CoreVoice> get others;

  /// The connection broke and is being mended.
  bool get mending;

  /// It broke for good, or the server ended it.
  bool get lost;

  bool get mic;
  bool get camera;
  bool get loud;
  Future<void> setMic(bool on);
  Future<void> setCamera(bool on);
  Future<void> setLoud(bool on);

  /// The other camera.
  Future<void> flip();

  Widget view(Object picture, {bool whole = false});

  Future<void> close();
}

class LiveKitLine extends CoreLine {
  lk.Room? _room;
  lk.BaseKeyProvider? _keys;
  bool _closed = false, _lost = false, _loud = false, _back = false;

  /// Smaller and slower video while the phone is warm.
  late final _cooler = CallCooler(() => _room);

  @override
  Future<void> open({required bool group}) async {
    await lk.LiveKitClient.initialize();
    // the way Element Call makes its keys, so both hear each other
    final how = rtc.KeyProviderOptions(
      sharedKey: false,
      ratchetSalt: Uint8List.fromList('LKFrameEncryptionKey'.codeUnits),
      ratchetWindowSize: 0,
      discardFrameWhenCryptorNotReady: true,
      keyDerivationAlgorithm: rtc.KeyDerivationAlgorithm.kHKDF,
      keyRingSize: 255,
    );
    final keys = _keys = lk.BaseKeyProvider(
      await rtc.frameCryptorFactory.createDefaultKeyProvider(how),
      how,
    );
    if (_closed) return;
    final room = _room = lk.Room(
      roomOptions: lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultCameraCaptureOptions: CallCooler.camera,
        defaultVideoPublishOptions: CallCooler.publish(group: group),
        defaultAudioCaptureOptions: const lk.AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          highPassFilter: true,
        ),
        encryption: lk.E2EEOptions(keyProvider: keys),
      ),
    );
    room.events.on<lk.RoomDisconnectedEvent>((_) {
      _lost = true;
      _tell();
    });
    room.addListener(_tell);
    _cooler.start();
  }

  void _tell() {
    if (!_closed) notifyListeners();
  }

  @override
  Future<void> key(
    Uint8List key,
    int index,
    String seat, {
    bool own = false,
  }) async {
    await _keys?.setRawKey(key, keyIndex: index, participantId: seat);
    if (own) {
      await _room?.e2eeManager?.setKeyIndex(index, participantIdentity: seat);
    }
  }

  @override
  Future<void> connect(
    String url,
    String pass, {
    required bool camera,
  }) async {
    final room = _room;
    if (room == null) return;
    await setLoud(camera);
    await room.connect(url, pass);
    if (_closed) return;
    await room.localParticipant?.setMicrophoneEnabled(true);
    if (camera && !_closed) {
      try {
        await room.localParticipant?.setCameraEnabled(true);
      } catch (_) {
        // no camera, or another app holds it: sound still works
      }
    }
    _tell();
  }

  CoreVoice _voice(lk.Participant p) {
    Object? camera, screen;
    for (final v in p.videoTrackPublications) {
      final track = v.track;
      if (track == null || v.muted) continue;
      if (v.isScreenShare) {
        screen = track;
      } else {
        camera = track;
      }
    }
    return CoreVoice(
      seat: p.identity,
      speaking: p.isSpeaking,
      mic: p.isMicrophoneEnabled(),
      camera: camera,
      screen: screen,
    );
  }

  @override
  CoreVoice? get me => switch (_room?.localParticipant) {
    final lk.LocalParticipant p => _voice(p),
    _ => null,
  };

  @override
  Map<String, CoreVoice> get others => {
    for (final p
        in _room?.remoteParticipants.values ?? const <lk.RemoteParticipant>[])
      p.identity: _voice(p),
  };

  @override
  bool get mending =>
      _room?.connectionState == lk.ConnectionState.reconnecting;
  @override
  bool get lost => _lost;

  @override
  bool get mic => _room?.localParticipant?.isMicrophoneEnabled() ?? true;
  @override
  bool get camera => _room?.localParticipant?.isCameraEnabled() ?? false;
  @override
  bool get loud => _loud;

  @override
  Future<void> setMic(bool on) async {
    await _room?.localParticipant?.setMicrophoneEnabled(on);
    _tell();
  }

  @override
  Future<void> setCamera(bool on) async {
    await _room?.localParticipant?.setCameraEnabled(on);
    _back = false;
    _tell();
  }

  @override
  Future<void> setLoud(bool on) async {
    _loud = on;
    await lk.AudioManager.instance.setSpeakerOutputPreferred(on);
    _tell();
  }

  @override
  Future<void> flip() async {
    final track = _room?.localParticipant?.videoTrackPublications
        .where((p) => !p.isScreenShare)
        .firstOrNull
        ?.track;
    if (track is! lk.LocalVideoTrack) return;
    _back = !_back;
    await track.setCameraPosition(
      _back ? lk.CameraPosition.back : lk.CameraPosition.front,
    );
    _tell();
  }

  @override
  Widget view(Object picture, {bool whole = false}) => lk.VideoTrackRenderer(
    picture as lk.VideoTrack,
    fit: whole ? lk.VideoViewFit.contain : lk.VideoViewFit.cover,
  );

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _cooler.stop();
    final room = _room;
    _room = null;
    if (room == null) return;
    room.removeListener(_tell);
    try {
      await room.disconnect();
    } catch (_) {
      // it wasn't connected
    }
    await room.dispose();
  }
}
