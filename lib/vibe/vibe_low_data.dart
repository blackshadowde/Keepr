// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/size_string.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

/// Low data mode (Settings > Chat): photos load only when tapped, GIFs don't
/// autoplay, photos you send are smaller, nothing is auto-saved.
abstract class VibeLowData {
  static bool get on => AppSettings.vibeLowData.value;

  /// Photos the user tapped to load in this session.
  static final Set<String> _allowed = {};

  static bool blocks(Event e) =>
      on && !_allowed.contains(e.eventId) && e.senderId != e.room.client.userID;

  static void allow(Event e) => _allowed.add(e.eventId);

  /// Longest side of photos you send.
  static int get sendMaxDimension => on ? 1024 : 1600;
}

/// Shows [placeholder] with a round load button until tapped (low data mode).
class VibeTapToLoad extends StatefulWidget {
  final Event event;
  final Widget placeholder;
  final Widget child;
  const VibeTapToLoad({
    required this.event,
    required this.placeholder,
    required this.child,
    super.key,
  });

  @override
  State<VibeTapToLoad> createState() => _VibeTapToLoadState();
}

class _VibeTapToLoadState extends State<VibeTapToLoad> {
  @override
  Widget build(BuildContext context) {
    if (!VibeLowData.blocks(widget.event)) return widget.child;
    final size = widget.event.infoMap['size'];
    return GestureDetector(
      onTap: () => setState(() => VibeLowData.allow(widget.event)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          widget.placeholder,
          // a round button in the middle, its size under it
          Semantics(
            button: true,
            label: 'Load photo',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.download_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                if (size is int) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      size.sizeString,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        shadows: [],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
