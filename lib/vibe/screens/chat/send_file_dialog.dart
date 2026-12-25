// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:async/async.dart' show Result;
import 'package:crop_image/crop_image.dart';
import 'package:cross_file/cross_file.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_hidden_media.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/image_edit_geometry.dart';
import 'package:vibe/vibe/screens/chat/trust_user_key_dialog.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:vibe/utils/other_party_can_receive.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/show_scaffold_dialog.dart';
import 'package:vibe/utils/size_string.dart';
import 'package:vibe/utils/start_push_foreground_service.dart';
import 'package:vibe/vibe/vibe_chunks.dart';
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/widgets/adaptive_dialogs/adaptive_dialog_action.dart';
import 'package:vibe/widgets/adaptive_dialogs/dialog_text_field.dart';
import 'package:flutter/cupertino.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart' hide Result;
import 'package:mime/mime.dart';

import 'package:vibe/utils/resize_video.dart';
import 'package:vibe/vibe/vibe_view_once.dart';
import 'package:vibe/vibe/vibe_swipe.dart';

class SendFileDialog extends StatefulWidget {
  final Room room;
  final List<XFile> files;
  final BuildContext outerContext;
  final String? threadLastEventId, threadRootEventId;

  /// The one to show first.
  final int initial;

  const SendFileDialog({
    required this.room,
    required this.files,
    required this.outerContext,
    required this.threadLastEventId,
    required this.threadRootEventId,
    this.initial = 0,
    super.key,
  });

  /// Crop, turn or draw on a photo. Null when nothing was changed.
  static Future<XFile?> edit(BuildContext context, XFile file) async {
    final bytes = await file.readAsBytes();
    if (!context.mounted) return null;
    final result = await showScaffoldDialog<Uint8List?>(
      context: context,
      builder: (_) => _ImageEditPage(bytes: bytes),
    );
    if (result == null) return null;
    final dot = file.name.lastIndexOf('.');
    final baseName = dot > 0 ? file.name.substring(0, dot) : file.name;
    return XFile.fromData(
      result,
      mimeType: 'image/png',
      name: '$baseName.png',
      length: result.length,
    );
  }

  @override
  SendFileDialogState createState() => SendFileDialogState();
}

class SendFileDialogState extends State<SendFileDialog> {
  bool compress = true;

  /// The other person can open it once, then it's gone.
  bool viewOnce = false;

  /// Blurred in the chat until someone taps it.
  bool hidden = false;

  /// Images smaller than 20kb don't need compression.
  static const int minSizeToCompress = 20 * 1000;

  final TextEditingController _labelTextController = TextEditingController();

  // photos: which one is big, and each file read once
  late int _page = widget.initial.clamp(0, widget.files.length - 1);
  late final _pager = PageController(initialPage: _page);
  final _bytes = <XFile, Future<Uint8List>>{};
  Future<Uint8List> _read(XFile f) => _bytes[f] ??= f.readAsBytes();

  /// Mutable working copy of [SendFileDialog.files]. Editing an image replaces
  /// its entry with a new [XFile] whose bytes, mimetype and filename extension
  /// all reflect the edit result (always PNG). Keeping bytes + mimetype in one
  /// object avoids drift between the preview, the upload and the extension.
  late final List<XFile> _files = List<XFile>.of(widget.files);

  /// The × on one: it isn't sent. Taking out the last one closes this.
  void _takeOut(int i) {
    if (_files.length == 1) {
      Navigator.of(context, rootNavigator: false).pop();
      return;
    }
    VibeHaptics.light();
    setState(() {
      _files.removeAt(i);
      if (_page > i || _page >= _files.length) _page--;
    });
    if (_pager.hasClients) _pager.jumpToPage(_page);
  }

  Future<void> _editImage(int index) async {
    final edited = await SendFileDialog.edit(context, _files[index]);
    if (!mounted || edited == null) return;
    setState(() => _files[index] = edited);
  }

  Future<void> _send(String? uniqueFileType) async {
    final l10n = L10n.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    final proceed = await showTrustUserInRoomDialog(context, widget.room);
    if (!context.mounted || !proceed) return;

    if (ForegroundServices.platformSupported) {
      await ForegroundServices.startService('send_files');
    } else {
      scaffoldMessenger.showLoadingSnackBar(
        l10n.sendingFilesDoNotExit(widget.files.length),
      );
    }
    // Bujji holds the camera (or the paper, for files) until it's all sent
    final job = _files.every((f) {
      final m = f.mimeType ?? lookupMimeType(f.path) ?? '';
      return m.startsWith('image') || m.startsWith('video');
    })
        ? 'photo'
        : 'file';
    BujjiLife.begin(job, max: const Duration(minutes: 30));
    try {
      if (!widget.room.otherPartyCanReceiveMessages) {
        throw OtherPartyCanNotReceiveMessages();
      }
      if (!mounted) return;
      Navigator.of(context, rootNavigator: false).pop(true);
      final clientConfig = await Result.capture(widget.room.client.getConfig());
      final serverLimit = clientConfig.asValue?.value.mUploadSize;

      for (var i = 0; i < _files.length; i++) {
        final xfile = _files[i];
        final MatrixFile file;
        MatrixImageFile? thumbnail;
        final mimeType = xfile.mimeType ?? lookupMimeType(xfile.path);

        // Generate video thumbnail
        if (PlatformInfos.isMobile &&
            mimeType != null &&
            mimeType.startsWith('video')) {
          thumbnail = await xfile.getVideoThumbnail();
        }

        // If file is a video, shrink it!
        if (PlatformInfos.isMobile &&
            mimeType != null &&
            mimeType.startsWith('video')) {
          final lengthResult = await Result.capture(xfile.length());
          final length = lengthResult.asValue?.value;
          scaffoldMessenger.clearSnackBars();
          scaffoldMessenger.showLoadingSnackBar(l10n.compressingVideo);
          file = await xfile.getVideoInfo(
            compress:
                length != null &&
                length > minSizeToCompress &&
                (compress || VibeLowData.on),
          );
          scaffoldMessenger.clearSnackBars();
          if (!ForegroundServices.platformSupported) {
            scaffoldMessenger.showLoadingSnackBar(
              l10n.sendingFilesDoNotExit(widget.files.length),
            );
          }
        } else {
          // Else we just create a MatrixFile
          file = MatrixFile(
            bytes: await _files[i].readAsBytes(),
            name: xfile.name,
            mimeType: mimeType,
          ).detectFileType;
        }

        // Vibe: too big for one upload -> warn, then send in parts.
        if (VibeChunks.needsSplit(file.bytes.length, serverLimit)) {
          final outer = widget.outerContext;
          if (!outer.mounted) return;
          scaffoldMessenger.clearSnackBars();
          final ok = await VibeChunks.confirm(outer, file, serverLimit);
          if (!ok) continue;
          await VibeChunks.send(
            widget.room,
            file,
            serverLimit,
            threadRootEventId: widget.threadRootEventId,
            threadLastEventId: widget.threadLastEventId,
          );
          continue;
        }

        final label = _labelTextController.text.trim();
        // the same id for the second try, so it replaces the photo that
        // failed instead of showing it twice
        final txid = widget.room.client.generateUniqueTransactionId();

        try {
          await widget.room.sendFileEvent(
            file,
            txid: txid,
            thumbnail: thumbnail,
            shrinkImageMaxDimension: compress
                ? VibeLowData.sendMaxDimension
                : null,
            extraContent: {
              if (label.isNotEmpty) 'body': label,
              if (viewOnce) VibeViewOnce.key: true,
              if (hidden) VibeHiddenMedia.key: <String, Object?>{},
            },
            threadRootEventId: widget.threadRootEventId as EventId?,
            threadLastEventId: widget.threadLastEventId as EventId?,
          );
        } on MatrixException catch (e) {
          final retryAfterMs = e.retryAfterMs;
          if (e.error != MatrixError.M_LIMIT_EXCEEDED || retryAfterMs == null) {
            rethrow;
          }
          final retryAfterDuration = Duration(
            milliseconds: retryAfterMs + 1000,
          );

          await Future.delayed(retryAfterDuration);

          await widget.room.sendFileEvent(
            file,
            txid: txid,
            thumbnail: thumbnail,
            shrinkImageMaxDimension: compress
                ? VibeLowData.sendMaxDimension
                : null,
            extraContent: {
              if (label.isNotEmpty) 'body': label,
              if (viewOnce) VibeViewOnce.key: true,
              if (hidden) VibeHiddenMedia.key: <String, Object?>{},
            },
            threadRootEventId: widget.threadRootEventId as EventId?,
            threadLastEventId: widget.threadLastEventId as EventId?,
          );
        }
      }
    } finally {
      BujjiLife.end(job);
      if (ForegroundServices.platformSupported) {
        await ForegroundServices.stopService('send_files');
      } else {
        scaffoldMessenger.clearSnackBars();
      }
    }

    return;
  }

  Future<String> _calcCombinedFileSize() async {
    final lengths = await Future.wait(_files.map((file) => file.length()));
    return lengths.fold<double>(0, (p, length) => p + length).sizeString;
  }

  @override
  void dispose() {
    _pager.dispose();
    _labelTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    var sendStr = L10n.of(context).sendFile;
    final uniqueFileType = _files
        .map((file) => file.mimeType ?? lookupMimeType(file.name))
        .map((mimeType) => mimeType?.split('/').first)
        .toSet()
        .singleOrNull;

    final fileName = _files.length == 1
        ? _files.single.name
        : L10n.of(context).countFiles(_files.length);
    final fileTypes = _files
        .map((file) => file.name.split('.').last)
        .toSet()
        .join(', ')
        .toUpperCase();

    if (uniqueFileType == 'image') {
      if (_files.length == 1) {
        sendStr = L10n.of(context).sendImage;
      } else {
        sendStr = L10n.of(context).sendImages(_files.length);
      }
    } else if (uniqueFileType == 'audio') {
      sendStr = L10n.of(context).sendAudio;
    } else if (uniqueFileType == 'video') {
      sendStr = L10n.of(context).sendVideo;
    }

    final compressionSupported =
        uniqueFileType != 'video' || PlatformInfos.isMobile;

    return FutureBuilder<String>(
      future: _calcCombinedFileSize(),
      builder: (context, snapshot) {
        final sizeString =
            snapshot.data ?? L10n.of(context).calculatingFileSize;
        if (uniqueFileType == 'image') {
          return _photos(context, sendStr, sizeString, compressionSupported);
        }

        return AlertDialog.adaptive(
          title: Text(sendStr),
          content: SizedBox(
            width: 256,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                children: [
                  const SizedBox(height: 12),
                  if (uniqueFileType == 'image')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: SizedBox(
                        height: 256,
                        child: Center(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: _files.length,
                            scrollDirection: Axis.horizontal,
                            itemBuilder: (context, i) => Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: Stack(
                                children: [
                                  Material(
                                    borderRadius: BorderRadius.circular(
                                      AppConfig.borderRadius / 2,
                                    ),
                                    color: Colors.black,
                                    clipBehavior: Clip.hardEdge,
                                    child: FutureBuilder(
                                      future: _files[i].readAsBytes(),
                                      builder: (context, snapshot) {
                                        final bytes = snapshot.data;
                                        if (bytes == null) {
                                          return const Center(
                                            child:
                                                CircularProgressIndicator.adaptive(),
                                          );
                                        }
                                        if (snapshot.error != null) {
                                          Logs().w(
                                            'Unable to preview image',
                                            snapshot.error,
                                            snapshot.stackTrace,
                                          );
                                          return const Center(
                                            child: SizedBox(
                                              width: 256,
                                              height: 256,
                                              child: Icon(
                                                Icons.broken_image_rounded,
                                                size: 64,
                                              ),
                                            ),
                                          );
                                        }
                                        return Image.memory(
                                          bytes,
                                          height: 256,
                                          width: _files.length == 1
                                              ? 256 - 36
                                              : null,
                                          fit: BoxFit.contain,
                                          errorBuilder: (context, e, s) {
                                            Logs().w(
                                              'Unable to preview image',
                                              e,
                                              s,
                                            );
                                            return const Center(
                                              child: SizedBox(
                                                width: 256,
                                                height: 256,
                                                child: Icon(
                                                  Icons.broken_image_rounded,
                                                  size: 64,
                                                ),
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: Material(
                                      color: Colors.black54,
                                      shape: const CircleBorder(),
                                      child: IconButton(
                                        tooltip: L10n.of(context).editImage,
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        onPressed: () => _editImage(i),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (uniqueFileType != 'image')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Row(
                        children: [
                          Icon(
                            uniqueFileType == null
                                ? Icons.description_rounded
                                : uniqueFileType == 'video'
                                ? Icons.video_file_rounded
                                : uniqueFileType == 'audio'
                                ? Icons.audio_file_rounded
                                : Icons.description_rounded,
                            size: 32,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisSize: .min,
                              crossAxisAlignment: .start,
                              children: [
                                Text(
                                  fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '$sizeString - $fileTypes',
                                  style: theme.textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_files.length == 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: DialogTextField(
                        controller: _labelTextController,
                        labelText: L10n.of(context).optionalMessage,
                        minLines: 1,
                        maxLines: 1,
                        maxLength: 255,
                        counterText: '',
                      ),
                    ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: viewOnce,
                    onChanged: (v) => setState(() => viewOnce = v),
                    title: const Text('View once'),
                    subtitle: const Text('Opens one time, then it\'s gone'),
                  ),
                  // Workaround for SwitchListTile.adaptive crashes in CupertinoDialog
                  if ({'image', 'video'}.contains(uniqueFileType))
                    Row(
                      crossAxisAlignment: .center,
                      children: [
                        if ({
                          TargetPlatform.iOS,
                          TargetPlatform.macOS,
                        }.contains(theme.platform))
                          CupertinoSwitch(
                            value: compressionSupported && compress,
                            onChanged: compressionSupported
                                ? (v) => setState(() => compress = v)
                                : null,
                          )
                        else
                          Switch.adaptive(
                            value: compressionSupported && compress,
                            onChanged: compressionSupported
                                ? (v) => setState(() => compress = v)
                                : null,
                          ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisSize: .min,
                            crossAxisAlignment: .start,
                            children: [
                              Row(
                                mainAxisSize: .min,
                                children: [
                                  Text(
                                    L10n.of(context).compress,
                                    style: theme.textTheme.titleMedium,
                                    textAlign: TextAlign.left,
                                  ),
                                ],
                              ),
                              if (!compress)
                                Text(
                                  ' ($sizeString)',
                                  style: theme.textTheme.labelSmall,
                                ),
                              if (!compressionSupported)
                                Text(
                                  L10n.of(context).notSupportedOnThisDevice,
                                  style: theme.textTheme.labelSmall,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            AdaptiveDialogAction(
              onPressed: () =>
                  Navigator.of(context, rootNavigator: false).pop(),
              child: Text(L10n.of(context).cancel),
            ),
            AdaptiveDialogAction(
              onPressed: () => _send(uniqueFileType),
              child: Text(L10n.of(context).send),
            ),
          ],
        );
      },
    );
  }

  /// Photos: a dark full screen with the picture big, your picks numbered
  /// below it, and the caption and send at the bottom.
  Widget _photos(
    BuildContext context,
    String sendStr,
    String sizeString,
    bool compressionSupported,
  ) {
    const ink = Color(0xFF0F1015);
    const field = Color(0xFF2A2C34);
    const soft = Color(0x1FFFFFFF);
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    final accent = dark ? cs.primary : cs.primaryContainer;
    final onAccent = dark ? cs.onPrimary : cs.onPrimaryContainer;
    Widget tool(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      bool on = false,
    }) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      style: IconButton.styleFrom(
        backgroundColor: on ? accent : soft,
        foregroundColor: on ? onAccent : Colors.white,
        fixedSize: const Size(46, 46),
      ),
      icon: Icon(icon, size: 22),
    );
    Widget picture(int i, BoxFit fit) => FutureBuilder<Uint8List>(
      future: _read(_files[i]),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        return Image.memory(
          bytes,
          fit: fit,
          errorBuilder: (_, _, _) => const Center(
            child: Icon(
              Icons.broken_image_rounded,
              color: Colors.white54,
              size: 48,
            ),
          ),
        );
      },
    );
    return Dialog.fullscreen(
      backgroundColor: ink,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  tool(
                    Icons.close_rounded,
                    L10n.of(context).cancel,
                    () => Navigator.of(context, rootNavigator: false).pop(),
                  ),
                  const Spacer(),
                  tool(
                    Icons.crop_rotate_rounded,
                    L10n.of(context).editImage,
                    () => _editImage(_page),
                  ),
                  const SizedBox(width: 8),
                  tool(
                    Icons.looks_one_rounded,
                    'View once',
                    () => setState(() => viewOnce = !viewOnce),
                    on: viewOnce,
                  ),
                  const SizedBox(width: 8),
                  tool(
                    Icons.visibility_off_rounded,
                    'Hide until tapped',
                    () => setState(() => hidden = !hidden),
                    on: hidden,
                  ),
                  if (compressionSupported) ...[
                    const SizedBox(width: 8),
                    tool(
                      Icons.hd_rounded,
                      'Full quality ($sizeString)',
                      () => setState(() => compress = !compress),
                      on: !compress,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: ColoredBox(
                    color: Colors.black,
                    child: PageView.builder(
                      controller: _pager,
                      itemCount: _files.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => picture(i, BoxFit.contain),
                    ),
                  ),
                ),
              ),
            ),
            if (_files.length > 1)
              SizedBox(
                height: 78,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  itemCount: _files.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 4),
                  itemBuilder: (context, i) => GestureDetector(
                    onTap: () => _pager.animateToPage(
                      i,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    ),
                    child: SizedBox.square(
                      dimension: 66,
                      child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 56,
                          height: 56,
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: i == _page ? accent : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: picture(i, BoxFit.cover),
                          ),
                        ),
                        ),
                        // leave this one out
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Semantics(
                            button: true,
                            label: 'Remove photo ${i + 1}',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _takeOut(i),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: onAccent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 8),
                    child: Text(
                      viewOnce ? '$sendStr · View once' : sendStr,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white60,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _files.length == 1
                            ? TextField(
                                controller: _labelTextController,
                                maxLength: 255,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Add a caption',
                                  hintStyle: const TextStyle(
                                    color: Colors.white54,
                                  ),
                                  filled: true,
                                  fillColor: field,
                                  counterText: '',
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 15,
                                  ),
                                  border: OutlineInputBorder(
                                    borderSide: BorderSide.none,
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                ),
                              )
                            : Container(
                                height: 52,
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                decoration: BoxDecoration(
                                  color: field,
                                  borderRadius: BorderRadius.circular(26),
                                ),
                                child: Text(
                                  sizeString,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        tooltip: L10n.of(context).send,
                        onPressed: () => _send('image'),
                        style: IconButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: onAccent,
                          fixedSize: const Size(52, 52),
                        ),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _EditMode { crop, draw }

/// The crop (a normalized rectangle held by [CropController]), the rotation
/// (quarter turns) and the drawn strokes are only composited into a single
/// full-resolution bitmap when the user saves.
///
/// Returns the edited image bytes (PNG) via [Navigator.pop], or null if the user
/// cancelled or made no changes (in which case the original file is kept).
class _ImageEditPage extends StatefulWidget {
  final Uint8List bytes;

  const _ImageEditPage({required this.bytes});

  @override
  State<_ImageEditPage> createState() => _ImageEditPageState();
}

class _ImageEditPageState extends State<_ImageEditPage> {
  static const List<Color> _palette = [
    Colors.red,
    Colors.orange,
    Colors.yellow,
    Colors.green,
    Colors.blue,
    Colors.purple,
    Colors.black,
    Colors.white,
  ];

  static const Rect _fullCrop = Rect.fromLTWH(0, 0, 1, 1);

  final CropController _cropController = CropController();

  /// Source image, decoded once at full resolution. Never mutated.
  ui.Image? _image;
  Object? _decodeError;

  _EditMode _mode = _EditMode.crop;

  /// Clockwise quarter turns applied on top of the crop. Kept separate from the
  /// crop controller so the crop rectangle always stays in the un-rotated image
  /// coordinate space, which keeps all stroke math rotation-free.
  int _quarterTurns = 0;

  /// Strokes, stored in source-image pixel coordinates (crop- and
  /// rotation-independent) so they stay anchored to the image content.
  final List<_Stroke> _strokes = [];
  Color _color = Colors.red;
  double _strokeWidth = 4.0;
  bool _eraser = false;
  bool _saving = false;

  /// View transform for the draw surface (two-finger pinch to zoom). Drawing
  /// happens with one finger; two fingers zoom via [InteractiveViewer].
  final TransformationController _drawTransform = TransformationController();

  /// Horizontal mirror (flip), applied together with rotation at save time.
  bool _mirror = false;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void dispose() {
    _cropController.dispose();
    _drawTransform.dispose();
    // Note: [_image] is intentionally not disposed here. A save may still be
    // rasterizing from it asynchronously when this page is popped; the engine's
    // finalizer reclaims the decoded image once it is no longer referenced.
    super.dispose();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);
    } catch (e, s) {
      Logs().w('Unable to decode image for editing', e, s);
      if (mounted) setState(() => _decodeError = e);
    }
  }

  Rect _cropRectPx(ui.Image image) {
    final c = _cropController.crop;
    return Rect.fromLTRB(
      c.left * image.width,
      c.top * image.height,
      c.right * image.width,
      c.bottom * image.height,
    );
  }

  bool get _hasEdits =>
      _strokes.isNotEmpty ||
      _quarterTurns % 4 != 0 ||
      _mirror ||
      _cropController.crop != _fullCrop;

  void _rotate(int direction) {
    if (_saving) return;
    setState(() => _quarterTurns += direction);
  }

  void _toggleMirror() {
    if (_saving) return;
    setState(() => _mirror = !_mirror);
  }

  /// Returns a horizontally mirrored copy of [image] (lossless, axis-aligned).
  Future<ui.Image> _flippedHorizontally(ui.Image image) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.translate(image.width.toDouble(), 0);
    canvas.scale(-1, 1);
    canvas.drawImage(image, Offset.zero, Paint());
    return recorder.endRecording().toImage(image.width, image.height);
  }

  /// Composites the current edits into a single full-resolution PNG.
  Future<Uint8List?> _compose(ui.Image image) async {
    // 1. Bake strokes onto the full-resolution image (only if there are any).
    var painted = image;
    if (_strokes.isNotEmpty) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = Size(image.width.toDouble(), image.height.toDouble());
      canvas.drawImage(image, Offset.zero, Paint());
      _StrokePainter(
        strokes: _strokes,
        sourceRect: Offset.zero & size,
      ).paint(canvas, size);
      painted = await recorder.endRecording().toImage(
        image.width,
        image.height,
      );
    }

    // 2. Crop (without rotation — the crop rect lives in the un-rotated frame).
    final cropped = await CropController.getCroppedBitmap(
      crop: _cropController.crop,
      rotation: CropRotation.up,
      image: painted,
    );
    if (!identical(painted, image)) painted.dispose();

    // 3. Mirror, then rotation — both lossless and in the same order as the
    //    on-screen preview (flip inside, rotation outside).
    var staged = cropped;
    if (_mirror) {
      staged = await _flippedHorizontally(cropped);
      cropped.dispose();
    }

    final rotation = imageEditorRotationForQuarterTurns(_quarterTurns);
    var output = staged;
    if (rotation != CropRotation.up) {
      output = await CropController.getCroppedBitmap(
        crop: _fullCrop,
        rotation: rotation,
        image: staged,
      );
      staged.dispose();
    }

    // 4. Encode to PNG.
    final data = await output.toByteData(format: ui.ImageByteFormat.png);
    output.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _save() async {
    if (_saving) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final image = _image;
    // Nothing was changed: keep the original file untouched (pop with null).
    if (image == null || !_hasEdits) {
      navigator.pop();
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await _compose(image);
      if (!mounted) return;
      navigator.pop(result);
    } catch (e, s) {
      Logs().w('Unable to save edited image', e, s);
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    final image = _image;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.editImage),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              tooltip: l10n.save,
              icon: const Icon(Icons.check_rounded),
              onPressed: image == null ? null : _save,
            ),
        ],
        bottom: image == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: SegmentedButton<_EditMode>(
                    segments: [
                      ButtonSegment(
                        value: _EditMode.crop,
                        icon: const Icon(Icons.crop_rounded),
                        label: Text(l10n.crop),
                      ),
                      ButtonSegment(
                        value: _EditMode.draw,
                        icon: const Icon(Icons.brush_outlined),
                        label: Text(l10n.draw),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: _saving
                        ? null
                        : (s) => setState(() {
                            _mode = s.first;
                            // Start each draw session at the un-zoomed fit.
                            // Gesture-state (active stroke, active pointers,
                            // multi-touch lock) lives inside [_DrawSurface] and
                            // is reset automatically because the widget is
                            // recreated whenever the user switches back.
                            _drawTransform.value = Matrix4.identity();
                          }),
                  ),
                ),
              ),
      ),
      body: _decodeError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.broken_image_rounded, size: 64),
                    const SizedBox(height: 16),
                    Text(l10n.oopsSomethingWentWrong),
                  ],
                ),
              ),
            )
          : image == null
          ? const Center(child: CircularProgressIndicator.adaptive())
          : Column(
              children: [
                Expanded(
                  // Inset from the screen edges so dragging crop handles or
                  // drawing near the border doesn't trigger the system back-
                  // swipe gesture.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20.0,
                      vertical: 12.0,
                    ),
                    child: RotatedBox(
                      quarterTurns: _quarterTurns,
                      child: Transform.flip(
                        flipX: _mirror,
                        child: _mode == _EditMode.crop
                            ? CropImage(
                                controller: _cropController,
                                // Decode a separate image from the original
                                // bytes for the crop widget. Sharing our
                                // [_image] via UiImageProvider is unsafe: when
                                // CropImage is unmounted (switching to draw),
                                // its Image widget disposes the underlying
                                // ui.Image — which would be our [_image],
                                // breaking draw mode and save.
                                image: Image.memory(widget.bytes),
                                overlayPainter: _strokes.isEmpty
                                    ? null
                                    : _StrokePainter(
                                        strokes: _strokes,
                                        sourceRect:
                                            Offset.zero &
                                            Size(
                                              image.width.toDouble(),
                                              image.height.toDouble(),
                                            ),
                                      ),
                              )
                            : _DrawSurface(
                                image: image,
                                cropPx: _cropRectPx(image),
                                strokes: _strokes,
                                color: _color,
                                strokeWidth: _strokeWidth,
                                eraser: _eraser,
                                transformController: _drawTransform,
                                onStrokesChanged: () => setState(() {}),
                              ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: _mode == _EditMode.crop
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: l10n.rotateLeft,
                                icon: const Icon(Icons.rotate_left_rounded),
                                onPressed: () => _rotate(-1),
                              ),
                              IconButton(
                                tooltip: l10n.rotateRight,
                                icon: const Icon(Icons.rotate_right_rounded),
                                onPressed: () => _rotate(1),
                              ),
                              IconButton(
                                tooltip: l10n.mirror,
                                isSelected: _mirror,
                                icon: const Icon(Icons.flip_rounded),
                                onPressed: _toggleMirror,
                              ),
                            ],
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  tooltip: l10n.draw,
                                  isSelected: !_eraser,
                                  icon: const Icon(Icons.brush_outlined),
                                  selectedIcon: const Icon(Icons.brush_rounded),
                                  onPressed: () =>
                                      setState(() => _eraser = false),
                                ),
                                IconButton(
                                  tooltip: l10n.eraser,
                                  isSelected: _eraser,
                                  icon: const Icon(
                                    Icons.cleaning_services_outlined,
                                  ),
                                  selectedIcon: const Icon(
                                    Icons.cleaning_services_rounded,
                                  ),
                                  onPressed: () =>
                                      setState(() => _eraser = true),
                                ),
                                Expanded(
                                  child: VibeNoBackSwipe(child: Slider(
                                    min: 1,
                                    max: 30,
                                    value: _strokeWidth,
                                    onChanged: (v) =>
                                        setState(() => _strokeWidth = v),
                                  )),
                                ),
                                IconButton(
                                  tooltip: l10n.undo,
                                  icon: const Icon(Icons.undo_rounded),
                                  onPressed: _strokes.isEmpty
                                      ? null
                                      : () => setState(_strokes.removeLast),
                                ),
                                IconButton(
                                  tooltip: l10n.clear,
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  onPressed: _strokes.isEmpty
                                      ? null
                                      : () => setState(_strokes.clear),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 48,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                ),
                                children: [
                                  for (final color in _palette)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4.0,
                                      ),
                                      child: GestureDetector(
                                        onTap: () => setState(() {
                                          _color = color;
                                          _eraser = false;
                                        }),
                                        child: Container(
                                          width: 32,
                                          height: 32,
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 8.0,
                                          ),
                                          decoration: BoxDecoration(
                                            color: color,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: !_eraser && _color == color
                                                  ? theme.colorScheme.primary
                                                  : Colors.grey,
                                              width: !_eraser && _color == color
                                                  ? 3
                                                  : 1,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

extension on ScaffoldMessengerState {
  void showLoadingSnackBar(String title) => showSnackBar(
    SnackBar(
      persist: true,
      content: Row(
        spacing: 8,
        children: [
          Expanded(child: Text(title, overflow: .ellipsis, maxLines: 1)),
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Freehand drawing surface with pinch-to-zoom.
///
/// This is a widget class (not a helper method on the parent state) so it gets
/// its own [BuildContext] and its own rebuild boundary — a pointer move only
/// invalidates this subtree, not the whole editor page.
///
/// Persistent editor state (the stroke list, current colour/width/eraser flag,
/// zoom transform) lives on the parent and is passed in as props; only the
/// pure gesture state (active stroke, currently-down pointers, multi-touch
/// lock) lives inside this widget. [onStrokesChanged] is called whenever a
/// stroke is added or discarded so the parent can rebuild consumers like the
/// undo/clear button enable state and the crop overlay preview.
class _DrawSurface extends StatefulWidget {
  final ui.Image image;
  final Rect cropPx;
  final List<_Stroke> strokes;
  final Color color;
  final double strokeWidth;
  final bool eraser;
  final TransformationController transformController;
  final VoidCallback onStrokesChanged;

  const _DrawSurface({
    required this.image,
    required this.cropPx,
    required this.strokes,
    required this.color,
    required this.strokeWidth,
    required this.eraser,
    required this.transformController,
    required this.onStrokesChanged,
  });

  @override
  State<_DrawSurface> createState() => _DrawSurfaceState();
}

class _DrawSurfaceState extends State<_DrawSurface> {
  /// The stroke the current one-finger gesture is drawing, or null when no
  /// stroke is active (e.g. during a two-finger zoom). Held by reference so a
  /// stroke can be fully discarded if the gesture turns into a pinch.
  _Stroke? _activeStroke;

  /// Currently active (touching) pointer ids on the draw surface.
  final Set<int> _pointers = {};

  /// True once a second finger has touched, until all fingers lift again. While
  /// set, drawing is suppressed so a pinch never draws — not at its start and
  /// not when lifting back down to one finger on release.
  bool _multiTouch = false;

  /// Removes a lifted pointer. Once all fingers are up, the multi-touch lock is
  /// released so a fresh single touch can draw again.
  void _endPointer(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.isEmpty) {
      setState(() {
        _multiTouch = false;
        _activeStroke = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cropPx = widget.cropPx;
    return Center(
      child: AspectRatio(
        aspectRatio: cropPx.width / cropPx.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            // Map a pointer position (viewport pixels) to source-image pixels,
            // going through the current zoom transform first.
            Offset toImagePx(Offset viewportPoint) => imageEditorLocalToImagePx(
              widget.transformController.toScene(viewportPoint),
              size,
              cropPx,
            );
            // Drawing is driven from raw pointer events (not InteractiveViewer's
            // gesture phases) so the real finger count decides draw vs. zoom.
            // The Listener is passive: it never enters the gesture arena, so
            // InteractiveViewer below still handles the two-finger pinch.
            return Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                _pointers.add(e.pointer);
                if (_pointers.length >= 2) {
                  // A pinch: this gesture is a zoom. Drop any stroke it started
                  // and block drawing until every finger has lifted again.
                  _multiTouch = true;
                  final active = _activeStroke;
                  if (active != null) {
                    widget.strokes.remove(active);
                    setState(() => _activeStroke = null);
                    widget.onStrokesChanged();
                  }
                  return;
                }
                if (_multiTouch) return;
                final stroke = _Stroke(
                  color: widget.color,
                  width: widget.strokeWidth * (cropPx.width / size.width),
                  eraser: widget.eraser,
                  points: [toImagePx(e.localPosition)],
                );
                widget.strokes.add(stroke);
                setState(() => _activeStroke = stroke);
                widget.onStrokesChanged();
              },
              onPointerMove: (e) {
                final active = _activeStroke;
                if (active == null || _multiTouch || _pointers.length != 1) {
                  return;
                }
                setState(() => active.points.add(toImagePx(e.localPosition)));
              },
              onPointerUp: (e) => _endPointer(e.pointer),
              onPointerCancel: (e) => _endPointer(e.pointer),
              child: InteractiveViewer(
                transformationController: widget.transformController,
                // One finger draws (via the Listener); two fingers pinch-zoom.
                panEnabled: false,
                minScale: 1,
                maxScale: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _CroppedImagePainter(
                        image: widget.image,
                        sourceRect: cropPx,
                      ),
                    ),
                    CustomPaint(
                      painter: _StrokePainter(
                        strokes: widget.strokes,
                        sourceRect: cropPx,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Stroke {
  final Color color;

  /// Stroke width, in source-image pixels.
  final double width;
  final bool eraser;

  /// Points, in source-image pixel coordinates.
  final List<Offset> points;

  _Stroke({
    required this.color,
    required this.width,
    required this.eraser,
    required this.points,
  });
}

/// Paints the [sourceRect] region (in image pixels) of [image] to fill the
/// canvas. Only repaints when the image or the crop changes, so freehand
/// drawing doesn't continuously re-rasterize the background.
class _CroppedImagePainter extends CustomPainter {
  final ui.Image image;
  final Rect sourceRect;

  const _CroppedImagePainter({required this.image, required this.sourceRect});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      sourceRect,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(covariant _CroppedImagePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.sourceRect != sourceRect;
}

/// Paints freehand [strokes] (stored in source-image pixel coordinates) onto a
/// canvas that shows the image region [sourceRect] scaled to fill the canvas.
class _StrokePainter extends CustomPainter {
  final List<_Stroke> strokes;
  final Rect sourceRect;

  const _StrokePainter({required this.strokes, required this.sourceRect});

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty) return;
    final scale = size.width / sourceRect.width;
    // saveLayer so eraser strokes (BlendMode.clear) only erase prior strokes
    // within this layer, not whatever is painted below it.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.translate(-sourceRect.left * scale, -sourceRect.top * scale);
    canvas.scale(scale);
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (stroke.eraser) {
        paint
          ..color = const Color(0xFF000000)
          ..blendMode = BlendMode.clear;
      } else {
        paint.color = stroke.color;
      }
      // A single point (a tap) renders as a dot.
      if (stroke.points.length == 1) {
        canvas.drawCircle(
          stroke.points.first,
          stroke.width / 2,
          Paint()
            ..color = paint.color
            ..blendMode = paint.blendMode
            ..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()
        ..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (final p in stroke.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StrokePainter oldDelegate) => true;
}
