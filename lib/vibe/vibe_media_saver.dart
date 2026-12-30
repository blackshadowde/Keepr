// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/matrix_sdk_extensions/event_extension.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_save_all.dart';
import 'package:vibe/vibe/vibe_updater.dart';
import 'package:vibe/widgets/mxc_image.dart';

/// Settings > Chat > "Save media to gallery": photos and videos you RECEIVE
/// are saved to the phone's gallery automatically, so they survive the
/// server deleting old media. Works while Vibe is open or syncing.
abstract class VibeMediaSaver {
  static final Set<String> _done = {};
  static Future<void> _queue = Future.value();

  /// Everything saved goes in one album.
  static String? get album => Platform.isAndroid ? 'Pictures/Keepr' : null;

  /// One save after another: several at once got in each other's way.
  static Future<void> inTurn(Future<void> Function() save) {
    final mine = _queue.then((_) => save());
    _queue = mine.catchError((_) {});
    return mine;
  }

  /// The photos of a stack, for [VibeSaveAll].
  static List<VibeSaveJob> jobs(List<Event> events) => [
    for (final e in events)
      (id: e.eventId, save: () => _save(e), look: () => _look(e)),
  ];

  static Widget _look(Event e) => MxcImage(
    event: e,
    width: 44,
    height: 44,
    fit: BoxFit.cover,
    placeholder: (_) => const SizedBox.shrink(),
  );

  /// The newest thing saved, to open in the phone's gallery.
  static String? _newest;
  static bool get canView => Platform.isAndroid && _newest != null;
  static void saved(AssetEntity a) => _newest =
      'content://media/external/${a.type == AssetType.video ? 'video' : 'images'}'
      '/media/${a.id}';

  static Future<void> view() async {
    final at = _newest;
    if (at == null) return;
    try {
      if (await launchUrlString(at, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    VibeNotices.show(
      const VibeNotice(
        "It's in your gallery, in the album Keepr",
        face: VibeNoticeMark(VibeNoticeKind.tick),
      ),
    );
  }

  /// Skip anything bigger than this (keeps memory and data use sane).
  static const _maxBytes = 60 * 1000 * 1000;

  /// Ask for gallery permission when the user turns the setting on.
  /// The Google Play build has no photo-library permission: Android 10+ lets
  /// an app add photos and videos to the gallery without one.
  static Future<bool> requestPermission() async {
    if (VibeUpdater.fromPlay || fake != null) return true;
    final p = await PhotoManager.requestPermissionExtend();
    return p.hasAccess;
  }

  static void onEvent(Event e) {
    if (!AppSettings.vibeSaveMedia.value || AppSettings.vibeLowData.value) {
      return;
    }
    if (e.type != EventTypes.Message) return;
    if (e.senderId == e.room.client.userID) return;
    // opens one time only: never kept
    if (e.content['chat.keepr.view_once'] == true) return;
    if (!e.status.isSynced || e.redacted) return;
    final type = e.messageType;
    if (type != MessageTypes.Image && type != MessageTypes.Video) return;
    // Only new messages, not old history loading in.
    if (DateTime.now().difference(e.originServerTs).inMinutes > 15) return;
    final size = e.infoMap['size'];
    if (size is int && size > _maxBytes) return;
    if (!_done.add(e.eventId)) return;
    // One at a time, in order.
    _queue = _queue.then((_) => _save(e)).catchError((Object err, StackTrace s) {
      Logs().w('Keepr: could not save media to gallery', err, s);
    });
  }

  /// The same for a message on the new engine: [file] fetches it.
  static void came(
    String id,
    Map<String, Object?> content,
    DateTime time,
    Future<Uint8List> Function() file,
  ) {
    if (!AppSettings.vibeSaveMedia.value || AppSettings.vibeLowData.value) {
      return;
    }
    final type = content['msgtype'];
    if (type != MessageTypes.Image && type != MessageTypes.Video) return;
    // opens one time only: never kept; stickers aren't photos
    if (content['chat.keepr.view_once'] == true ||
        content['chat.keepr.sticker'] == true) {
      return;
    }
    if (DateTime.now().difference(time).inMinutes > 15) return;
    final info = content['info'];
    final size = info is Map ? info['size'] : null;
    if (size is int && size > _maxBytes) return;
    if (!_done.add(id)) return;
    final said = content['filename'] ?? content['body'];
    unawaited(
      inTurn(() async {
        if (!await requestPermission()) return;
        await put(
          await file(),
          said is String && said.isNotEmpty
              ? said.split('/').last
              : 'keepr_${time.millisecondsSinceEpoch}',
          photo: type == MessageTypes.Image,
        );
      }).catchError((Object err, StackTrace s) {
        Logs().w('Keepr: could not save media to gallery', err, s);
      }),
    );
  }

  /// The download button on a photo or video: straight into the phone's
  /// gallery (no file picker). Other files still go through Save as.
  static Future<void> save(BuildContext context, Event e) async {
    final t = e.messageType;
    if (t != MessageTypes.Image && t != MessageTypes.Video) {
      await e.saveFile(context);
      return;
    }
    final what = t == MessageTypes.Image ? 'photo' : 'video';
    final ok = await one(what, _look(e), () => inTurn(() => _save(e)));
    if (ok) _done.add(e.eventId);
  }

  /// Saves one photo or video and says so.
  static Future<bool> one(
    String what,
    Widget look,
    Future<void> Function() save,
  ) async {
    if (!await requestPermission()) {
      VibeNotices.show(
        const VibeNotice(
          'Allow Keepr to add photos in your phone settings, then try again',
          face: VibeNoticeMark(VibeNoticeKind.alert),
        ),
      );
      return false;
    }
    VibeNotices.show(
      VibeNotice(
        'Saving $what',
        face: const VibeNoticeMark(VibeNoticeKind.busy),
        stay: VibeNotice.forever,
      ),
    );
    try {
      await save();
      VibeNotices.show(
        VibeNotice(
          what == 'photo' ? 'Photo saved' : 'Video saved',
          face: VibeNoticePile([look]),
          action: canView ? 'View' : null,
          onAction: view,
        ),
      );
      return true;
    } catch (err, s) {
      Logs().w('Keepr: could not save to gallery', err, s);
      VibeNotices.show(
        VibeNotice(
          "Couldn't save the $what",
          face: const VibeNoticeMark(VibeNoticeKind.alert),
        ),
      );
      return false;
    }
  }

  static Future<void> _save(Event e) async {
    if (!await requestPermission()) return;
    final file = await e.downloadAndDecryptAttachment();
    var name = file.name;
    if (name.isEmpty) name = 'vibe_${e.originServerTs.millisecondsSinceEpoch}';
    await put(file.bytes, name, photo: e.messageType == MessageTypes.Image);
  }

  /// Into the gallery. Tests look here instead.
  @visibleForTesting
  static Future<void> Function(Uint8List bytes, String name, bool photo)? fake;

  static Future<void> put(
    Uint8List bytes,
    String name, {
    required bool photo,
  }) async {
    if (fake case final f?) return f(bytes, name, photo);
    if (photo) {
      saved(await PhotoManager.editor.saveImage(
        bytes,
        filename: name,
        title: name,
        relativePath: album,
      ));
    } else {
      final dir = await getTemporaryDirectory();
      final tmp = File('${dir.path}/$name');
      await tmp.writeAsBytes(bytes, flush: true);
      try {
        saved(await PhotoManager.editor.saveVideo(
          tmp,
          title: name,
          relativePath: album,
        ));
      } finally {
        if (await tmp.exists()) await tmp.delete();
      }
    }
  }
}
