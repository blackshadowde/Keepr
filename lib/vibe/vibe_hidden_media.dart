// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

/// Photos and videos sent as hidden: they stay blurred in the chat until
/// someone taps them. Uses the mark other Matrix apps use (MSC4193).
extension VibeHiddenMedia on Event {
  static const key = 'page.codeberg.everypizza.msc4193.spoiler';

  bool get isHiddenMedia {
    if (messageType != MessageTypes.Image &&
        messageType != MessageTypes.Video) {
      return false;
    }
    final mark = content[key];
    return mark != null && mark != false;
  }
}

/// "Hidden, tap to see" on a blurred photo or video.
class VibeHiddenLabel extends StatelessWidget {
  const VibeHiddenLabel({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        shape: const StadiumBorder(),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(KeeprIcons.visibility_off, size: 17, color: Colors.white),
            SizedBox(width: 7),
            Text(
              'Tap to see',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
