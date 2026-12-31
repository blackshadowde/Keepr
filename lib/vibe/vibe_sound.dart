// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// Keepr's own notification sounds (android/app/src/main/res/raw), picked in
/// Settings > Notifications. Android fixes a channel's sound once it exists,
/// so every sound has its own channel.
abstract class VibeSound {
  static const options = <String, String>{
    'keepr_chime': 'Keepr chime',
    'keepr_pop': 'Pop',
    'keepr_bell': 'Bell',
    'keepr_pluck': 'Pluck',
    'keepr_glass': 'Glass',
    'keepr_wood': 'Wood',
    'keepr_air': 'Air',
    'system': 'Phone default',
    'silent': 'Silent',
    'custom': 'Your own sound',
  };

  static const _customKey = 'chat.keepr.custom_sound';

  /// Your own sound: where it is, its name, and a number for its channel.
  static Map<String, Object?>? get _custom {
    try {
      final m = jsonDecode(AppSettings.store.getString(_customKey) ?? 'null');
      return m is Map ? Map<String, Object?>.from(m) : null;
    } catch (_) {
      return null;
    }
  }

  static String get current {
    final v = AppSettings.vibeNotificationSound.value;
    if (v == 'custom' && _custom == null) return 'keepr_chime';
    return options.containsKey(v) ? v : 'keepr_chime';
  }

  /// What the settings row shows.
  static String get label =>
      current == 'custom' ? '${_custom?['name'] ?? options['custom']}' : options[current]!;

  static String get channelId => current == 'system'
      ? AppConfig.pushNotificationsChannelId
      : current == 'custom'
      ? '${AppConfig.pushNotificationsChannelId}_custom_${_custom?['id']}'
      : '${AppConfig.pushNotificationsChannelId}_$current';

  static bool get playSound => current != 'silent';

  static AndroidNotificationSound? get sound => current.startsWith('keepr_')
      ? RawResourceAndroidNotificationSound(current)
      : current == 'custom'
      ? UriAndroidNotificationSound('${_custom?['uri']}')
      : null;

  /// Pick a sound file for notifications. Android only lets a notification
  /// play sounds it can read, so a copy goes to the phone's Notifications
  /// folder (Notifications/Keepr). Each pick gets its own channel, since a
  /// channel's sound can't change once it exists.
  static Future<bool> pickCustom(BuildContext context) async {
    final files = await selectFiles(context, type: FileType.audio);
    if (files.isEmpty) return false;
    final file = files.first;
    try {
      final uri = await const MethodChannel('vibe/system').invokeMethod<String>(
        'addNotificationSound',
        {'path': file.path, 'name': file.name},
      );
      if (uri == null) return false;
      final dot = file.name.lastIndexOf('.');
      await AppSettings.store.setString(
        _customKey,
        jsonEncode({
          'uri': uri,
          'name': dot > 0 ? file.name.substring(0, dot) : file.name,
          'id': DateTime.now().millisecondsSinceEpoch,
        }),
      );
      await AppSettings.vibeNotificationSound.setItem('custom');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Plays the picked sound as a test notification.
  static Future<void> test() async {
    try {
      await FlutterLocalNotificationsPlugin().show(
        id: 4242,
        title: 'Keepr',
        body: 'This is how new messages sound.',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            'Incoming messages',
            importance: Importance.high,
            sound: sound,
            playSound: playSound,
          ),
        ),
      );
    } catch (_) {}
  }
}

/// Settings row: pick the sound, hear it.
class VibeSoundTile extends StatefulWidget {
  const VibeSoundTile({super.key});

  @override
  State<VibeSoundTile> createState() => _VibeSoundTileState();
}

class _VibeSoundTileState extends State<VibeSoundTile> {
  @override
  Widget build(BuildContext context) => VibeSettingsRow(
    icon: KeeprIcons.volume_up,
    title: 'Sound',
    subtitle: VibeSound.label,
    trailing: IconButton(
      tooltip: 'Play',
      icon: const Icon(KeeprIcons.play_arrow),
      onPressed: VibeSound.test,
    ),
    onTap: () async {
      final picked = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Notification sound'),
          children: [
            for (final e in VibeSound.options.entries)
              if (e.key != 'custom' || PlatformInfos.isAndroid)
                RadioListTile<String>(
                  value: e.key,
                  groupValue: VibeSound.current,
                  title: Text(e.key == 'custom' ? 'Your own sound…' : e.value),
                  subtitle: e.key == 'custom' && VibeSound.current == 'custom'
                      ? Text(VibeSound.label)
                      : null,
                  onChanged: (v) => Navigator.of(c).pop(v),
                ),
          ],
        ),
      );
      if (picked == null || !context.mounted) return;
      if (picked == 'custom') {
        // a new file each time it's picked, even when one is set already
        final ok = await VibeSound.pickCustom(context);
        if (!ok) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Couldn't use that sound")),
            );
          }
          return;
        }
      } else {
        await AppSettings.vibeNotificationSound.setItem(picked);
      }
      if (mounted) setState(() {});
      await VibeSound.test();
    },
  );
}
