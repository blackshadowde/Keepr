// SPDX-License-Identifier: AGPL-3.0-or-later

// The choices of the Look page both engines share: Classic or Expressive, your
// colour, and the playful parts as switches.
import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// Classic or Expressive: two small chats to pick from.
class VibeStylePick extends StatelessWidget {
  final ValueChanged<bool> onPick;
  const VibeStylePick({required this.onPick, super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      spacing: 12,
      children: [
        for (final (classic, name) in const [
          (true, 'Classic'),
          (false, 'Expressive'),
        ])
          Expanded(child: _one(context, classic, name)),
      ],
    ),
  );

  Widget _one(BuildContext context, bool classic, String name) {
    final cs = Theme.of(context).colorScheme;
    final on = VibeClassic.on == classic;
    final dark = cs.brightness == Brightness.dark;
    Widget bubble(Color c, double wide, bool mine) => Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: wide,
        height: 18,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
    final colours = classic
        ? [
            dark ? const Color(0xFF2F3338) : const Color(0xFFE3E6EA),
            const Color(0xFF2068F8),
            dark ? const Color(0xFF2F3338) : const Color(0xFFE3E6EA),
          ]
        : dark
        ? const [Color(0xFF6B4A57), Color(0xFF4B4F8F), Color(0xFF3F5F50)]
        : const [Color(0xFFF3CBD9), Color(0xFFC9CCFA), Color(0xFFC6E6D3)];
    return Semantics(
      button: true,
      selected: on,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on ? null : () => onPick(classic),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
          decoration: BoxDecoration(
            color: VibeSettingsStyle.card(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              width: 2,
              color: on ? cs.primary : cs.primary.withValues(alpha: 0),
            ),
          ),
          child: Column(
            children: [
              bubble(colours[0], 84, false),
              bubble(colours[1], 70, true),
              bubble(colours[2], 56, false),
              const SizedBox(height: 6),
              Text(
                name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: on ? cs.primary : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The accents of the classic look.
class VibeColourPick extends StatelessWidget {
  final String now;
  final ValueChanged<Color> onPick;
  const VibeColourPick({required this.now, required this.onPick, super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (name, c) in VibeClassic.colours)
          Semantics(
            button: true,
            selected: now == VibeClassicTheme.idOf(c),
            label: name,
            child: InkResponse(
              radius: 28,
              onTap: () => onPick(c),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                child: now == VibeClassicTheme.idOf(c)
                    ? const Icon(
                        KeeprIcons.check,
                        color: Colors.white,
                        size: 22,
                      )
                    : null,
              ),
            ),
          ),
      ],
    ),
  );
}

/// What Classic leaves off, one switch each.
class VibePersonality extends StatelessWidget {
  final VoidCallback onChanged;
  const VibePersonality({required this.onChanged, super.key});

  @override
  Widget build(BuildContext context) {
    Widget one(
      IconData icon,
      String title,
      bool value,
      Future<void> Function(bool on) set,
    ) => VibeSwitchRow(
      icon: icon,
      title: title,
      value: value,
      onChanged: (on) async {
        await set(on);
        onChanged();
      },
    );
    return VibeSettingsGroup(
      title: 'Personality',
      rows: [
        one(
          KeeprIcons.group,
          'Coloured messages',
          AppSettings.vibeTheirColour.value != 'plain',
          (on) => AppSettings.vibeTheirColour.setItem(on ? 'own' : 'plain'),
        ),
        one(KeeprIcons.layers, 'Glass', VibeClassic.hasGlass, VibeClassic.glass),
        one(
          KeeprIcons.pets,
          'Bujji',
          VibeBuddy.inChat,
          (on) => VibeBuddy.set(on: on ? true : null, inChat: on),
        ),
        one(
          KeeprIcons.auto_awesome,
          'Message effects',
          AppSettings.vibeEffects.value,
          AppSettings.vibeEffects.setItem,
        ),
      ],
    );
  }
}
