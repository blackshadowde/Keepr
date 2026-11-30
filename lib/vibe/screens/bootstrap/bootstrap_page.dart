// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/bootstrap/view_model/bootstrap_view_model.dart';
import 'package:vibe/vibe/screens/bootstrap/widgets/new_passphrase_view.dart';
import 'package:vibe/vibe/screens/bootstrap/widgets/restore_bootstrap_view.dart';
import 'package:vibe/vibe/screens/bootstrap/widgets/store_recovery_key_view.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:vibe/widgets/layouts/login_scaffold.dart';
import 'package:vibe/widgets/matrix.dart';
import 'package:vibe/widgets/view_model_builder.dart';
import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_signing_in.dart';
import 'package:go_router/go_router.dart';

class BootstrapPage extends StatelessWidget {
  final bool reset;
  const BootstrapPage({required this.reset, super.key});

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder(
      create: () =>
          BootstrapViewModel(client: Matrix.of(context).client, reset: reset),
      builder: (context, viewModel, _) {
        final cryptoIdentityState = viewModel.value.cryptoIdentityState;
        if (cryptoIdentityState?.connected == true && !reset) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => viewModel.goToRoomsPageAfterSuccess(context),
          );
        }

        final title = cryptoIdentityState == null
            ? L10n.of(context).loadingPleaseWait
            : cryptoIdentityState.initialized && !viewModel.value.reset
            ? L10n.of(context).restoreCryptoIdentity
            : viewModel.value.reset
            ? viewModel.value.recoveryKey != null
                  ? L10n.of(context).youAreReadyToStart
                  : L10n.of(context).resetCryptoIdentity
            : L10n.of(context).setUpCryptoIdentity;

        return LoginScaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: viewModel.value.recoveryKey != null
                ? null
                : CloseButton(
                    onPressed: () async {
                      if (!reset) {
                        final consent = await showOkCancelAlertDialog(
                          context: context,
                          title: L10n.of(context).skipChatBackup,
                          message: L10n.of(context).skipChatBackupWarning,
                          okLabel: L10n.of(context).skip,
                          isDestructive: true,
                        );
                        if (consent != OkCancelResult.ok) return;
                        if (!context.mounted) return;
                      }
                      context.go('/rooms');
                    },
                  ),
            // loading and unlocking show their own words under your picture
            title: cryptoIdentityState == null ||
                    viewModel.value.recoveryKey != null ||
                    (cryptoIdentityState != null &&
                        cryptoIdentityState.initialized &&
                        !viewModel.value.reset)
                ? null
                : Text(title),
          ),

          // getting ready: your picture in the turning ring, and what's
          // happening in plain words under it, in the middle of the screen
          body: cryptoIdentityState == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VibeRingPicture(
                          client: Matrix.of(context).client,
                          busy: true,
                        ),
                        const SizedBox(height: 32),
                        const Text(
                          'Getting your chats ready',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Looking for your older messages',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : !cryptoIdentityState.initialized || viewModel.value.reset
              ? viewModel.value.recoveryKey == null
                    ? NewPassphraseView(viewModel)
                    : StoreRecoveryKeyView(viewModel)
              : RestoreBootstrapView(viewModel),
        );
      },
    );
  }
}
