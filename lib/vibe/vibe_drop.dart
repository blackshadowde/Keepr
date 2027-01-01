// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:cross_file/cross_file.dart';
import 'package:flutter/services.dart';

typedef _Taker = ({
  Object owner,
  void Function(bool hovering) hover,
  void Function(List<XFile> files) drop,
  void Function(String words)? words,
});

/// Photos, videos, files and words dragged in from other apps on Android (a
/// screenshot preview, Photos, Files in split screen). The open chat listens; the
/// native side is VibeDropNative.kt.
abstract class VibeDrop {
  static const _channel = MethodChannel('vibe/drop');
  static final _open = <_Taker>[];
  static DateTime? _seen;

  /// A drag was over the open chat a moment ago. Some phones also hand the
  /// dropped files over as a share, which would open the chat picker for
  /// files the chat already has.
  static bool get justDropped =>
      _open.isNotEmpty &&
      _seen != null &&
      DateTime.now().difference(_seen!) < const Duration(seconds: 4);

  /// The chat on screen takes the drops (the newest one wins; when it closes,
  /// the one under it takes them again).
  static void attach(
    Object owner, {
    required void Function(bool hovering) hover,
    required void Function(List<XFile> files) drop,
    void Function(String words)? words,
  }) {
    _open
      ..removeWhere((t) => t.owner == owner)
      ..add((owner: owner, hover: hover, drop: drop, words: words));
    _channel.setMethodCallHandler(_handle);
  }

  static void detach(Object owner) {
    _open.removeWhere((t) => t.owner == owner);
  }

  static Future<void> _handle(MethodCall call) async {
    _seen = DateTime.now();
    final to = _open.lastOrNull;
    switch (call.method) {
      case 'enter':
        to?.hover(true);
      case 'exit':
        to?.hover(false);
      case 'words':
        to?.hover(false);
        final words = call.arguments;
        if (words is String && words.isNotEmpty) to?.words?.call(words);
      case 'drop':
        to?.hover(false);
        final files = <XFile>[
          for (final f in (call.arguments as List? ?? const []))
            if (f is Map)
              XFile(
                f['path'] as String,
                mimeType: f['mime'] as String?,
                name: f['name'] as String?,
              ),
        ];
        if (files.isNotEmpty) to?.drop(files);
    }
  }
}
