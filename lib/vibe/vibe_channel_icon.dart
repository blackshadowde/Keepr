// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:flutter/material.dart';

/// The icon in front of a channel or group: one that fits its name where
/// there's an obvious one, a chat bubble otherwise.
IconData vibeChannelIcon([String name = '', bool voice = false]) {
  if (voice) return KeeprIcons.mic;
  final n = name.toLowerCase();
  bool has(String words) => RegExp('(^|[^a-z])($words)').hasMatch(n);
  if (has('announce|news|update|release')) return KeeprIcons.campaign;
  if (has('help|support|question|faq')) return KeeprIcons.help;
  if (has('rule|guide|info|welcome|read.?me')) return KeeprIcons.menu_book;
  if (has('music|song')) return KeeprIcons.music_note;
  if (has('photo|picture|media|gallery|art')) return KeeprIcons.image;
  if (has('dev|code|bug')) return KeeprIcons.code;
  if (has('game|gaming')) return KeeprIcons.sports_esports;
  return KeeprIcons.chat_bubble;
}
