// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/config/app_config.dart';

/// An answer under a question. The pane it's in gives it its shape
/// (vibe_dialog.dart); with [bigButtons] it's a wide one in a column.
class AdaptiveDialogAction extends StatelessWidget {
  final VoidCallback? onPressed;

  /// The likely answer: filled when it's a wide one.
  final bool autofocus;
  final bool bigButtons;
  final Widget child;
  const AdaptiveDialogAction({
    required this.onPressed,
    required this.child,
    this.autofocus = false,
    this.bigButtons = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (!bigButtons) {
      return TextButton(
        onPressed: onPressed,
        autofocus: autofocus,
        child: child,
      );
    }
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: ElevatedButton(
        onPressed: onPressed,
        autofocus: autofocus,
        style: ElevatedButton.styleFrom(
          backgroundColor: autofocus ? cs.primary : cs.surfaceBright,
          foregroundColor: autofocus ? cs.onPrimary : cs.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConfig.borderRadius),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// A tile that can be tapped; darker while it can't.
class AdaptiveDialogInkWell extends StatelessWidget {
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Widget child;
  const AdaptiveDialogInkWell({
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: onTap == null ? cs.surfaceContainer : cs.surfaceBright,
      borderRadius: BorderRadius.circular(AppConfig.borderRadius / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Tiles in a row: an icon over a word.
class AdaptiveIconTextButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const AdaptiveIconTextButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.secondary;
    return Expanded(
      child: AdaptiveDialogInkWell(
        onTap: onTap,
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: ink),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}
