// SPDX-License-Identifier: AGPL-3.0-or-later

// Gets picked photos, videos, files and voice messages ready to send on the
// new engine.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart' show MatrixImageFileResizeArguments;
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_compress/video_compress.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/utils/custom_image_resizer.dart';
import 'package:vibe/utils/ogg_opus_remuxer.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// How the waiting files are sent.
class CoreFileChoice {
  final bool full;
  final bool once;
  final bool hidden;
  const CoreFileChoice({
    this.full = false,
    this.once = false,
    this.hidden = false,
  });

  bool get none => !full && !once && !hidden;

  String get words => [
    if (once) 'View once',
    if (hidden) 'Hidden until tapped',
    if (full) 'Full quality',
  ].join(' · ');
}

abstract class CoreFiles {
  static String mimeOf(XFile f) =>
      f.mimeType ??
      lookupMimeType(f.name) ??
      lookupMimeType(f.path) ??
      'application/octet-stream';

  static Future<CoreOutgoing> ready(XFile f, CoreFileChoice how) async {
    final mime = mimeOf(f);
    final kind = mime.split('/').first;
    if (kind == 'video' && PlatformInfos.isMobile) {
      final v = await _video(f, mime, how);
      if (v != null) return v;
    }
    if (kind == 'image') {
      final p = await _photo(f, mime, how);
      if (p != null) return p;
    }
    final path = f.path;
    final there = path.isNotEmpty && await File(path).exists();
    return CoreOutgoing(
      name: f.name,
      mime: mime,
      size: await f.length(),
      path: there ? path : null,
      // the path only does when the name is right
      bytes: there && path.split('/').last == f.name
          ? null
          : await f.readAsBytes(),
      once: how.once,
    );
  }

  static Future<({Uint8List bytes, int width, int height, String mime})?>
  _small(Uint8List picture) async {
    final s = await customImageResizer(
      MatrixImageFileResizeArguments(
        bytes: picture,
        maxDimension: 800,
        fileName: 'small',
        calcBlurhash: false,
      ),
    );
    final mime = s?.mimeType;
    return s == null || mime == null
        ? null
        : (bytes: s.bytes, width: s.width, height: s.height, mime: mime);
  }

  static Future<CoreOutgoing?> _photo(
    XFile f,
    String mime,
    CoreFileChoice how,
  ) async {
    final bytes = await f.readAsBytes();
    // smaller, and without where it was taken
    final r = await customImageResizer(
      MatrixImageFileResizeArguments(
        bytes: bytes,
        maxDimension: VibeLowData.sendMaxDimension,
        fileName: f.name,
        calcBlurhash: true,
      ),
    );
    // not a picture this phone can read: goes as a file
    if (r == null || (r.originalWidth ?? 0) == 0) return null;
    // moving ones, small ones and full quality stay as they are
    final whole = how.full || r.mimeType == null || bytes.length < 20 * 1000;
    final dot = f.name.lastIndexOf('.');
    return CoreOutgoing(
      name: whole ? f.name : '${dot > 0 ? f.name.substring(0, dot) : f.name}.jpg',
      mime: whole ? mime : r.mimeType!,
      size: whole ? bytes.length : r.bytes.length,
      bytes: whole ? bytes : r.bytes,
      width: whole ? r.originalWidth : r.width,
      height: whole ? r.originalHeight : r.height,
      blur: r.blurhash,
      small: bytes.length < 60 * 1000 ? null : await _small(bytes),
      once: how.once,
      hidden: how.hidden,
    );
  }

  static Future<CoreOutgoing?> _video(
    XFile f,
    String mime,
    CoreFileChoice how,
  ) async {
    try {
      final still = await VideoCompress.getByteThumbnail(f.path);
      final small = still == null ? null : await _small(still);
      final smaller =
          (!how.full || VibeLowData.on) && await f.length() > 20 * 1000;
      final info = smaller
          // never the original: it's the one in your gallery
          ? await VideoCompress.compressVideo(f.path, deleteOrigin: false)
          : await VideoCompress.getMediaInfo(f.path);
      final path = info?.path ?? f.path;
      final done = File(path);
      final name = path == f.path
          ? f.name
          : '${f.name.replaceFirst(RegExp(r'\.\w+$'), '')}.mp4';
      return CoreOutgoing(
        name: name,
        mime: path == f.path ? mime : 'video/mp4',
        size: await done.length(),
        path: path,
        bytes: path.split('/').last == name ? null : await done.readAsBytes(),
        // the picture knows which way up it is
        width: small?.width ?? info?.width,
        height: small?.height ?? info?.height,
        length: info?.duration == null
            ? null
            : Duration(milliseconds: info!.duration!.round()),
        small: small,
        once: how.once,
        hidden: how.hidden,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<CoreOutgoing> voice(
    String path,
    int ms,
    List<int> wave,
    String name,
  ) async {
    var bytes = await XFile(path).readAsBytes();
    // Android writes them in a slightly broken form that some phones can't
    // play: repacked, the sound itself is the same
    if (PlatformInfos.isAndroid && name.endsWith('.ogg')) {
      bytes = remuxOggOpus(bytes);
    }
    final ogg = name.endsWith('.ogg');
    return CoreOutgoing(
      name: name,
      mime: ogg ? 'audio/ogg' : lookupMimeType(name) ?? 'audio/mp4',
      size: bytes.length,
      bytes: bytes,
      length: Duration(milliseconds: ms),
      wave: [for (final w in wave) (w / 1024).clamp(0.0, 1.0)],
    );
  }

  /// A pasted or keyboard picture as a file.
  static Future<XFile> keep(Uint8List bytes, String mime) async {
    final end = extensionFromMime(mime) ?? 'png';
    final name = 'image_${DateTime.now().millisecondsSinceEpoch}.$end';
    if (kIsWeb) return XFile.fromData(bytes, mimeType: mime, name: name);
    final file = File('${(await getTemporaryDirectory()).path}/$name');
    await file.writeAsBytes(bytes);
    return XFile(file.path, mimeType: mime);
  }
}

/// Quality, view once and hidden, for all the waiting files together.
Future<void> showCoreFileChoice(
  BuildContext context,
  CoreFileChoice now,
  ValueChanged<CoreFileChoice> onChanged,
) => showVibeSheet<void>(
  context: context,
  useRootNavigator: true,
  showDragHandle: true,
  backgroundColor: VibeSettingsStyle.page(context),
  builder: (_) => _Choice(now, onChanged),
);

class _Choice extends StatefulWidget {
  final CoreFileChoice now;
  final ValueChanged<CoreFileChoice> onChanged;
  const _Choice(this.now, this.onChanged);

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  late CoreFileChoice _c = widget.now;

  void _set(CoreFileChoice c) {
    setState(() => _c = c);
    widget.onChanged(c);
  }

  @override
  Widget build(BuildContext context) {
    Widget row(
      IconData icon,
      String title,
      bool on,
      CoreFileChoice Function(bool on) next,
    ) => VibeSettingsRow(
      icon: icon,
      title: title,
      trailing: Switch(value: on, onChanged: (v) => _set(next(v))),
      onTap: () => _set(next(!on)),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: VibeCard(
          children: [
            row(
              KeeprIcons.looks_one,
              'View once',
              _c.once,
              (v) => CoreFileChoice(full: _c.full, once: v, hidden: _c.hidden),
            ),
            row(
              KeeprIcons.visibility_off,
              'Hide until tapped',
              _c.hidden,
              (v) => CoreFileChoice(full: _c.full, once: _c.once, hidden: v),
            ),
            row(
              KeeprIcons.hd,
              'Full quality',
              _c.full,
              (v) => CoreFileChoice(full: v, once: _c.once, hidden: _c.hidden),
            ),
          ],
        ),
      ),
    );
  }
}
