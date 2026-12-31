// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_motion.dart';

/// One thing to pick from [showModalActionPopup].
class AdaptiveModalAction<T> {
  final String label;
  final T value;
  final Icon? icon;
  final bool isDefaultAction;

  /// It removes or ends something: in red.
  final bool isDestructive;
  const AdaptiveModalAction({
    required this.label,
    required this.value,
    this.icon,
    this.isDefaultAction = false,
    this.isDestructive = false,
  });
}

/// A pane with a few things to pick from. Null when it was closed.
Future<T?> showModalActionPopup<T>({
  required BuildContext context,
  required List<AdaptiveModalAction<T>> actions,
  String? title,
  String? message,
  String? cancelLabel,
  bool useRootNavigator = true,
}) => showVibeSheet<T>(
  context: context,
  useRootNavigator: useRootNavigator,
  isScrollControlled: true,
  sheetAnimationStyle: vibeSheetStyle,
  clipBehavior: Clip.hardEdge,
  constraints: BoxConstraints(
    maxWidth: 512,
    maxHeight: MediaQuery.sizeOf(context).height - 32,
  ),
  builder: (context) {
    final theme = Theme.of(context);
    Widget row(AdaptiveModalAction<T> a) => ListTile(
      leading: a.icon,
      title: Text(
        a.label,
        maxLines: 1,
        style: a.isDestructive
            ? TextStyle(
                color: theme.colorScheme.error,
                fontWeight: a.isDefaultAction ? FontWeight.bold : null,
              )
            : null,
      ),
      onTap: () => Navigator.of(context).pop(a.value),
    );
    return ListView(
      shrinkWrap: true,
      children: [
        if (title != null || message != null) ...[
          ListTile(
            title: title == null
                ? null
                : Text(title, style: theme.textTheme.labelSmall),
            subtitle: message == null ? null : Text(message),
          ),
          const Divider(height: 1),
        ],
        for (final a in actions) row(a),
        if (cancelLabel != null) ...[
          const Divider(height: 1),
          ListTile(
            title: Text(cancelLabel),
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ],
    );
  },
);
