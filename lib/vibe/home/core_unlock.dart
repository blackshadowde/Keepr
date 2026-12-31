// SPDX-License-Identifier: AGPL-3.0-or-later

// Unlocking encrypted messages on the new engine with the recovery key.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_recovery.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_security_ui.dart' show vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';

/// On top of the chats while this device can't read them.
class CoreUnlockRow extends StatelessWidget {
  final CoreAccount account;
  const CoreUnlockRow(this.account, {super.key});

  @override
  Widget build(BuildContext context) => VibeCard(
    children: [
      VibeSettingsRow(
        icon: KeeprIcons.key,
        title: 'Unlock your messages',
        onTap: () => CoreUnlock.show(context, account),
      ),
    ],
  );
}

class CoreUnlock extends StatefulWidget {
  final CoreAccount account;
  const CoreUnlock({required this.account, super.key});

  static Future<void> show(BuildContext context, CoreAccount account) =>
      showVibeSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: VibeSettingsStyle.page(context),
        builder: (_) => CoreUnlock(account: account),
      );

  @override
  State<CoreUnlock> createState() => _CoreUnlockState();
}

class _CoreUnlockState extends State<CoreUnlock> {
  final _key = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_kept());
  }

  /// "Keep it on this phone" was ticked when the key was made: it's filled in.
  Future<void> _kept() async {
    try {
      final key = await const FlutterSecureStorage().read(
        key: 'ssss_recovery_key_${widget.account.id}',
      );
      if (key != null && mounted && _key.text.isEmpty) _key.text = key;
    } catch (_) {
      // typed by hand then
    }
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy || _key.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.account.keys.unlock(_key.text);
      if (!mounted) return;
      VibeHaptics.medium();
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Unlocked. Older messages are coming.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = CoreProblem.from(e).kind == CoreTrouble.wrongKey
            ? "That isn't this account's recovery key."
            : coreSay(e, chat: true);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Unlock your messages',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            "They're encrypted. This device needs your keys to read them.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              color: VibeSettingsStyle.text2(context),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _key,
            readOnly: _busy,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _unlock(),
            decoration: vibeFieldDecoration(
              context,
              hint: 'Recovery key',
              errorText: _problem,
              suffix: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Paste',
                    icon: const Icon(KeeprIcons.content_paste),
                    onPressed: () async {
                      final d = await Clipboard.getData(Clipboard.kTextPlain);
                      final t = d?.text;
                      if (t != null && mounted) _key.text = t.trim();
                    },
                  ),
                  IconButton(
                    tooltip: _hidden ? 'Show' : 'Hide',
                    icon: Icon(
                      _hidden
                          ? KeeprIcons.visibility_off
                          : KeeprIcons.visibility,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: _busy ? null : _unlock,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Unlock'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    final under = Navigator.of(context).context;
                    Navigator.of(context).pop();
                    unawaited(
                      CoreRecoveryPane.startOver(under, widget.account),
                    );
                  },
            child: const Text('I lost my key: start over'),
          ),
        ],
      ),
    ),
  );
}
