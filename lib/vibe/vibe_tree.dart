// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// Back and "more" along the top of a middle pane (person or community).
class VibeTreeTop extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback? onMore;
  const VibeTreeTop({required this.onBack, this.onMore, super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          VibeRoundButton(
            icon: KeeprIcons.arrow_back,
            tooltip: 'Back',
            onTap: onBack,
          ),
          const Spacer(),
          if (onMore != null)
            VibeRoundButton(
              icon: KeeprIcons.more_vert,
              tooltip: 'Settings',
              onTap: onMore,
            ),
        ],
      ),
    );
  }
}

/// A folding section in the Settings look: a small capital label (tap it to
/// fold), then its rows in one rounded card.
class VibeTreeSection extends StatefulWidget {
  final String title;

  /// Small text at the end of the title ("3 in voice").
  final String? note;

  /// "+" at the end of the title (add a channel).
  final VoidCallback? onAdd;
  final List<Widget> children;
  const VibeTreeSection({
    required this.title,
    required this.children,
    this.note,
    this.onAdd,
    super.key,
  });

  @override
  State<VibeTreeSection> createState() => _VibeTreeSectionState();
}

class _VibeTreeSectionState extends State<VibeTreeSection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final sub = VibeSettingsStyle.text2(context);
    final small = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.96,
      color: sub,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(32, 20, 16, 0),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small,
                          ),
                        ),
                        // only a folded section says it can open
                        AnimatedOpacity(
                          opacity: _open ? 0 : 1,
                          duration: const Duration(milliseconds: 180),
                          child: Icon(KeeprIcons.expand_more, size: 18, color: sub),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.note != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 20, 32, 0),
                  child: Text(widget.note!, style: small),
                ),
              if (widget.onAdd != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 16, 0),
                  child: IconButton(
                    tooltip: 'Add',
                    onPressed: widget.onAdd,
                    icon: Icon(
                      KeeprIcons.add,
                      size: 22,
                      color: VibeSettingsStyle.text(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? VibeCard(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  children: widget.children,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// One row in a [VibeTreeSection]: icon, name, small text at the end and
/// an unread count. [selected] gives it a soft tint; [nested] indents it
/// under the row above (a thread under its channel).
class VibeTreeRow extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String label;

  /// A quieter line under the name (the newest message).
  final String? hint;
  final String? meta;
  final int unread;
  final bool bold;
  final bool selected;
  final bool nested;
  final Color? color;
  final Color? iconColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const VibeTreeRow({
    required this.label,
    this.icon,
    this.leading,
    this.hint,
    this.meta,
    this.unread = 0,
    this.bold = false,
    this.selected = false,
    this.nested = false,
    this.color,
    this.iconColor,
    this.trailing,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final on = bold || unread > 0;
    final sub = VibeSettingsStyle.text2(context);
    final fg = color ?? VibeSettingsStyle.text(context);
    return Material(
      color: selected ? cs.primary.withAlpha(0x29) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: nested ? 44 : 56),
          child: Padding(
            padding: EdgeInsets.fromLTRB(nested ? 38 : 14, 8, 14, 8),
            child: Row(
              children: [
                  if (nested)
                    Icon(icon, size: 18, color: iconColor ?? sub)
                  else
                    leading ??
                        VibeIconTile(
                          icon ?? KeeprIcons.chat_bubble,
                          color: iconColor,
                        ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: nested ? 14.5 : 15.5,
                            height: 1.25,
                            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                            color: fg,
                          ),
                        ),
                        if (hint != null && hint!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              hint!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, height: 1.3, color: sub),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (meta != null && meta!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        meta!,
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                    ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ] else if (unread > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
            ),
          ),
        ),
      ),
    );
  }
}
