// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/bootstrap/view_model/bootstrap_view_model.dart';
import 'package:vibe/vibe/screens/key_verification/key_verification_dialog.dart';
import 'package:vibe/utils/localized_exception_extension.dart';
import 'package:vibe/utils/matrix_sdk_extensions/device_extension.dart';
import 'package:vibe/vibe/vibe_security_ui.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vibe/vibe/vibe_signing_in.dart';
import 'package:matrix/encryption/utils/key_verification.dart';
import 'package:matrix/matrix.dart';

class RestoreBootstrapView extends StatelessWidget {
  final BootstrapViewModel viewModel;

  const RestoreBootstrapView(this.viewModel, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final keyVerification = viewModel.value.keyVerification;
    if (keyVerification != null) {
      Logs().v('Key verification state:', keyVerification.state);
      if (keyVerification.state == KeyVerificationState.askSas) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          KeyVerificationDialog(request: keyVerification).show(context);
        });
      }
    }
    final devices = viewModel.value.connectedDevices ?? [];
    final failed =
        keyVerification != null &&
        (keyVerification.state == KeyVerificationState.error ||
            viewModel.value.noSecretsreceived);
    final confirmed = keyVerification?.state == KeyVerificationState.done;
    final client = viewModel.client;
    final names = devices
        .map((d) => d.displayname)
        .where((n) => n.isNotEmpty)
        .take(3)
        .join(', ');

    // one choice: an icon, its words, and what it needs below
    Widget option({
      required Widget lead,
      required String title,
      required String sub,
      Widget? below,
      Widget? end,
    }) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              lead,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              ?end,
            ],
          ),
          if (below != null) ...[const SizedBox(height: 14), below],
        ],
      ),
    );
    Widget tile(IconData icon, Color bg, Color fg) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: 22, color: fg),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        // your picture in the ring, as signing in left it
        Center(
          child: VibeRingPicture(
            client: client,
            size: 112,
            busy: viewModel.value.isLoading || viewModel.value.waitingForSecrets,
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Unlock your older messages',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15),
        ),
        const SizedBox(height: 8),
        Text(
          "They're encrypted. This phone needs your keys to read them.",
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.5, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        if (keyVerification != null)
          option(
            lead: confirmed
                ? tile(KeeprIcons.check, const Color(0xFF2E9E5B), Colors.white)
                : failed
                ? tile(KeeprIcons.phonelink_erase, cs.errorContainer, cs.onErrorContainer)
                : VibePulse(
                    color: cs.primary,
                    child: tile(KeeprIcons.smartphone, cs.primaryContainer, cs.onPrimaryContainer),
                  ),
            title: confirmed ? 'Confirmed' : 'Confirm on your other phone',
            sub: confirmed
                ? 'Your older messages are unlocking.'
                : viewModel.value.waitingForSecrets
                ? 'Getting your keys…'
                : viewModel.value.noSecretsreceived
                ? L10n.of(context).noKeysTransmitted
                : failed
                ? "It didn't go through."
                : names.isEmpty
                ? "Open Keepr there and tap Yes, it's me."
                : "Open Keepr on $names and tap Yes, it's me.",
            end: confirmed
                ? null
                : TextButton(
                    onPressed: viewModel.value.isLoading
                        ? null
                        : viewModel.retryKeyVerification,
                    child: Text(failed ? L10n.of(context).tryAgain : 'Send again'),
                  ),
          ),
        option(
          lead: tile(KeeprIcons.key, cs.primaryContainer, cs.onPrimaryContainer),
          title: 'Use your recovery key',
          sub: 'The one you saved when you set it up',
          below: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                readOnly: viewModel.value.isLoading,
                obscureText: viewModel.value.obscureText,
                controller: viewModel.enterPassphraseOrRecovController,
                minLines: 1,
                maxLines: viewModel.value.obscureText ? 1 : 4,
                onSubmitted: (_) => viewModel.unlock(context),
                decoration: vibeFieldDecoration(
                  context,
                  hint: L10n.of(context).passphraseOrKey,
                  errorText: viewModel.value.unlockWithError?.toLocalizedString(
                    context,
                  ),
                  suffix: IconButton(
                    icon: Icon(
                      viewModel.value.obscureText
                          ? KeeprIcons.visibility_off
                          : KeeprIcons.visibility,
                      color: cs.onSurfaceVariant,
                    ),
                    onPressed: viewModel.toggleObscureText,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              VibeButton(
                label: viewModel.value.passphraseOrRecoveryKeyEntered
                    ? L10n.of(context).unlock
                    : L10n.of(context).openFile,
                tonal: !viewModel.value.passphraseOrRecoveryKeyEntered,
                loading: viewModel.value.isLoading,
                onPressed: viewModel.value.passphraseOrRecoveryKeyEntered
                    ? () => viewModel.unlock(context)
                    : () => viewModel.openRecoveryKeyFile(context),
              ),
            ],
          ),
        ),
        // not now: older messages stay locked until later
        TextButton(
          onPressed: () async {
            final consent = await showOkCancelAlertDialog(
              context: context,
              title: L10n.of(context).skipChatBackup,
              message: L10n.of(context).skipChatBackupWarning,
              okLabel: L10n.of(context).skip,
              isDestructive: true,
            );
            if (consent != OkCancelResult.ok || !context.mounted) return;
            context.go('/rooms');
          },
          style: TextButton.styleFrom(
            foregroundColor: cs.onSurfaceVariant,
            minimumSize: const Size.fromHeight(44),
          ),
          child: const Text('Not now (older messages stay locked)'),
        ),
        TextButton(
          onPressed: () async {
            final consent = await showOkCancelAlertDialog(
              context: context,
              title: L10n.of(context).warning,
              message: L10n.of(context).resetAccountWarning,
              isDestructive: true,
              okLabel: L10n.of(context).resetAccount,
            );
            if (consent != OkCancelResult.ok) return;
            if (!context.mounted) return;
            viewModel.startResetAccount();
          },
          style: TextButton.styleFrom(
            foregroundColor: cs.error,
            minimumSize: const Size.fromHeight(40),
          ),
          child: const Text('Lost your key? Start over'),
        ),
      ],
    );
  }
}
