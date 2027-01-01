// SPDX-License-Identifier: AGPL-3.0-or-later

// Turns the classic style on and off in tests.
import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/vibe_classic.dart';

Future<void> classicLook(bool on) async {
  await AppSettings.vibeTheirColour.setItem(on ? 'plain' : 'own');
  await AppSettings.vibeEffects.setItem(!on);
  await VibeClassic.glass(!on);
  await VibeBuddy.set(inChat: !on);
  await AppSettings.vibeClassic.setItem(on);
}

ColorScheme classicColours(Brightness b) =>
    VibeClassicTheme.byId(VibeClassicTheme.first)!.scheme(b);
