// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/bootstrap/view_model/bootstrap_view_model.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

class StoreRecoveryKeyView extends StatefulWidget {
  final BootstrapViewModel viewModel;
  const StoreRecoveryKeyView(this.viewModel, {super.key});

  @override
  State<StoreRecoveryKeyView> createState() => _StoreRecoveryKeyViewState();
}

class _StoreRecoveryKeyViewState extends State<StoreRecoveryKeyView> {
  // Continue waits for the tick, so nobody skips past their key
  bool _saved = false;

  BootstrapViewModel get viewModel => widget.viewModel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final key = viewModel.value.recoveryKey ?? '';
    // four groups a line, easier to copy by hand
    final groups = key.split(RegExp(r'\s+'));
    final lines = [
      for (var i = 0; i < groups.length; i += 4)
        groups.skip(i).take(4).join(' '),
    ].join('\n');
    final tonal = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      backgroundColor: cs.primaryContainer,
      foregroundColor: cs.onPrimaryContainer,
      textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Center(
          child: Container(
            width: 112,
            height: 112,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: cs.primaryContainer, width: 3),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.primaryContainer,
              ),
              child: Icon(
                KeeprIcons.key,
                size: 38,
                color: cs.onPrimaryContainer,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Save your recovery key',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.12,
            letterSpacing: -.3,
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'It opens your older messages on a new phone. Keep it where only '
            'you can reach it.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          decoration: BoxDecoration(
            color: VibeSettingsStyle.card(context),
            borderRadius: BorderRadius.circular(24),
          ),
          child: SelectableText(
            lines,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              height: 1.7,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: FilledButton.icon(
                style: tonal,
                onPressed: () => VibeShare.share(key, context, copyOnly: true),
                icon: const Icon(KeeprIcons.copy, size: 20),
                label: Text(L10n.of(context).copy),
              ),
            ),
            Expanded(
              child: FilledButton.icon(
                style: tonal,
                onPressed: () =>
                    viewModel.toggleRecoveryKeyDownloaded(true, context),
                icon: Icon(
                  viewModel.value.recoveryKeyDownloaded
                      ? KeeprIcons.check
                      : KeeprIcons.save_alt,
                  size: 20,
                ),
                label: const Text('Save to files'),
              ),
            ),
          ],
        ),
        if (viewModel.supportsSecureStorage) ...[
          const SizedBox(height: 10),
          VibeSwitchRow(
            title: _getSecureStorageLocalizedName(context),
            value: viewModel.value.recoveryKeyStoredInSecureStorage,
            onChanged: viewModel.toggleRecoveryKeyStoredInSecureStorage,
          ),
        ],
        const SizedBox(height: 8),
        CheckboxListTile.adaptive(
          value: _saved,
          activeColor: cs.primary,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          onChanged: (v) => setState(() => _saved = v == true),
          title: const Text("I've saved it somewhere safe"),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          onPressed: _saved ? () => context.go('/rooms') : null,
          child: Text(L10n.of(context).continueText),
        ),
      ],
    );
  }

  String _getSecureStorageLocalizedName(BuildContext context) {
    if (PlatformInfos.isAndroid) {
      return L10n.of(context).storeInAndroidKeystore;
    }
    if (PlatformInfos.isIOS || PlatformInfos.isMacOS) {
      return L10n.of(context).storeInAppleKeyChain;
    }
    return L10n.of(context).storeSecurlyOnThisDevice;
  }
}
