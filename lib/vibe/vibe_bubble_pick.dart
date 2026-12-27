// SPDX-License-Identifier: AGPL-3.0-or-later

// Customisation: how messages in a row look, one card or a bubble each.
import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_message.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

class VibeBubblePick extends StatefulWidget {
  final VoidCallback? onChanged;
  const VibeBubblePick({this.onChanged, super.key});

  @override
  State<VibeBubblePick> createState() => _VibeBubblePickState();
}

class _VibeBubblePickState extends State<VibeBubblePick> {
  Future<void> _pick(bool bubbles) async {
    if (AppSettings.vibeBubbles.value == bubbles) return;
    VibeHaptics.selection();
    await AppSettings.vibeBubbles.setItem(bubbles);
    if (mounted) setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      spacing: 10,
      children: [
        for (final (bubbles, label) in const [
          (false, 'One card'),
          (true, 'Separate bubbles'),
        ])
          Expanded(child: _choice(context, bubbles, label)),
      ],
    ),
  );

  Widget _choice(BuildContext context, bool bubbles, String label) {
    final cs = Theme.of(context).colorScheme;
    final on = AppSettings.vibeBubbles.value == bubbles;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pick(bubbles),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
          decoration: BoxDecoration(
            color: VibeSettingsStyle.card(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: on ? cs.primary : cs.primary.withValues(alpha: 0),
              width: 2,
            ),
          ),
          child: Column(
            children: [
              // three of theirs, then one of yours
              SizedBox(
                height: 104,
                child: LayoutBuilder(
                  builder: (context, box) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, w) in const [.56, .72, .46].indexed)
                        Padding(
                          padding: EdgeInsets.only(
                            left: 9,
                            top: bubbles && i > 0 ? 2 : 0,
                          ),
                          child: _piece(
                            context,
                            width: box.maxWidth * (bubbles ? w : .72),
                            words: box.maxWidth * w - 26,
                            bubbles: bubbles,
                            at: i,
                          ),
                        ),
                      const Spacer(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: box.maxWidth * .5,
                          height: 22,
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _piece(
    BuildContext context, {
    required double width,
    required double words,
    required bool bubbles,
    required int at,
  }) {
    final cs = Theme.of(context).colorScheme;
    final last = at == 2;
    return SizedBox(
      width: width,
      height: 22,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: VibeBubblePainter(
                color: cs.surfaceContainerHighest,
                left: true,
                top: at == 0 ? 11 : (bubbles ? 4 : 0),
                bottom: last ? 11 : (bubbles ? 4 : 0),
                farTop: at == 0 || bubbles ? 11 : 0,
                farBottom: last || bubbles ? 11 : 0,
                low: bubbles,
                line: at > 0 && !bubbles
                    ? cs.onSurface.withValues(alpha: .12)
                    : null,
              ),
            ),
          ),
          Positioned(
            left: bubbles && !last ? 10 : 16,
            top: 9,
            child: Container(
              width: words < 10 ? 10 : words,
              height: 4,
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: .28),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // their picture beside the last one
          if (last)
            Positioned(
              left: -9,
              top: bubbles ? 7 : 2,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: cs.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: VibeSettingsStyle.card(context),
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
