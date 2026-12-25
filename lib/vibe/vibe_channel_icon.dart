// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';

/// The icon in front of a channel or group: one that fits its name where
/// there's an obvious one, a chat bubble otherwise.
IconData vibeChannelIcon([String name = '', bool voice = false]) {
  if (voice) return Icons.mic_rounded;
  final n = name.toLowerCase();
  bool has(String words) => RegExp('(^|[^a-z])($words)').hasMatch(n);
  if (has('announce|news|update|release')) return Icons.campaign_rounded;
  if (has('help|support|question|faq')) return Icons.help_rounded;
  if (has('rule|guide|info|welcome|read.?me')) return Icons.menu_book_rounded;
  if (has('music|song')) return Icons.music_note_rounded;
  if (has('photo|picture|media|gallery|art')) return Icons.image_rounded;
  if (has('dev|code|bug')) return Icons.code_rounded;
  if (has('game|gaming')) return Icons.sports_esports_rounded;
  return Icons.chat_bubble_rounded;
}
