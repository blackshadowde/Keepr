// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:vibe/core/core_notice.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/vibe_sound.dart';

/// One message as its notification shows it.
class CoreRing {
  final int id;
  final String group, payload;
  final CoreNoticeKind kind;

  /// Only says there's a new message.
  final bool hidden;
  final String name, person, text, me;

  /// Null in a chat with one person.
  final String? chatName;
  final DateTime time;
  final List<int>? picture;
  const CoreRing({
    required this.id,
    required this.group,
    required this.payload,
    required this.kind,
    required this.hidden,
    required this.name,
    required this.person,
    required this.text,
    required this.me,
    required this.time,
    this.chatName,
    this.picture,
  });
}

/// Android's notifications.
class CoreBell {
  const CoreBell();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static const _icon = 'vibe_notification';

  static AndroidNotificationDetails _details({
    required String group,
    StyleInformation? style,
    List<AndroidNotificationAction>? actions,
    bool summary = false,
    bool quiet = false,
  }) => AndroidNotificationDetails(
    VibeSound.channelId,
    'Incoming messages',
    icon: _icon,
    sound: VibeSound.sound,
    playSound: VibeSound.playSound,
    silent: quiet,
    importance: Importance.high,
    priority: Priority.max,
    category: AndroidNotificationCategory.message,
    groupKey: group,
    setAsGroupSummary: summary,
    styleInformation: style,
    actions: actions,
  );

  Future<void> show(CoreRing r) async {
    if (r.hidden) {
      await _plugin.show(
        id: r.id,
        title: 'Keepr',
        body: 'New message',
        payload: r.payload,
        notificationDetails: NotificationDetails(
          android: _details(group: r.group),
        ),
      );
      return _summary(r.group);
    }
    final face = r.picture == null ? null : await _round(r.picture!);
    final message = Message(
      r.text,
      r.time,
      Person(
        key: r.person,
        name: r.name,
        icon: face == null ? null : ByteArrayAndroidIcon(face),
      ),
    );
    // the chat's earlier messages stay above the new one
    MessagingStyleInformation? before;
    try {
      before = await AndroidFlutterLocalNotificationsPlugin()
          .getActiveNotificationMessagingStyle(id: r.id);
    } catch (_) {
      // it starts anew
    }
    before?.messages?.add(message);
    await _plugin.show(
      id: r.id,
      payload: r.payload,
      notificationDetails: NotificationDetails(
        android: _details(
          group: r.group,
          style:
              before ??
              MessagingStyleInformation(
                Person(key: r.me, name: 'You'),
                conversationTitle: r.chatName,
                groupConversation: r.chatName != null,
                messages: [message],
              ),
          actions: r.kind != CoreNoticeKind.message
              ? null
              : const [
                  AndroidNotificationAction(
                    CoreNotices.reply,
                    'Reply',
                    inputs: [
                      AndroidNotificationActionInput(label: 'Write a message'),
                    ],
                    allowGeneratedReplies: true,
                    semanticAction: SemanticAction.reply,
                  ),
                  AndroidNotificationAction(
                    CoreNotices.read,
                    'Mark as read',
                    semanticAction: SemanticAction.markAsRead,
                  ),
                ],
        ),
      ),
    );
    await _summary(r.group);
  }

  /// Answered while Keepr was closed.
  Future<void> waits(int id, String group, String payload) => _plugin.show(
    id: id,
    title: 'Keepr',
    body: 'Your answer goes out when you open Keepr',
    payload: payload,
    notificationDetails: NotificationDetails(
      android: _details(group: group, quiet: true),
    ),
  );

  Future<void> clear(int id, String group) async {
    await _plugin.cancel(id: id);
    await _summary(group);
  }

  /// Android folds several into one; it needs one more to hold them.
  Future<void> _summary(String group) async {
    final id = group.hashCode;
    final all = (await _plugin.getActiveNotifications())
        .where((n) => n.groupKey == group)
        .toList();
    final up = all.any((n) => n.id == id);
    final some = all.where((n) => n.id != id).length;
    if (some < 2) {
      if (up && some == 0) await _plugin.cancel(id: id);
      return;
    }
    if (up) return;
    await _plugin.show(
      id: id,
      notificationDetails: NotificationDetails(
        android: _details(group: group, summary: true, quiet: true),
      ),
    );
  }

  static Future<Uint8List?> _round(List<int> bytes) async {
    const size = 128.0;
    try {
      final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      final image = (await codec.getNextFrame()).image;
      final w = image.width.toDouble(), h = image.height.toDouble();
      final side = w < h ? w : h;
      final pen = ui.PictureRecorder();
      ui.Canvas(pen)
        ..clipPath(
          ui.Path()..addOval(const ui.Rect.fromLTWH(0, 0, size, size)),
        )
        ..drawImageRect(
          image,
          ui.Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side),
          const ui.Rect.fromLTWH(0, 0, size, size),
          ui.Paint()..filterQuality = ui.FilterQuality.medium,
        );
      final out = await pen.endRecording().toImage(size ~/ 1, size ~/ 1);
      final png = await out.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      out.dispose();
      codec.dispose();
      return png?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
