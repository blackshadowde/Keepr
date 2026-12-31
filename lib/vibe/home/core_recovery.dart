// SPDX-License-Identifier: AGPL-3.0-or-later

// The recovery key on the new engine: making one, changing it, and starting
// over when it's lost.
import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_unlock.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_security_ui.dart'
    show VibeButton, VibeHeroIcon, vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';

abstract class CoreRecoveryPane {
  /// Whatever fits: unlocking this device, a first key, or another one.
  static Future<void> show(BuildContext context, CoreAccount account) =>
      switch (account.keys.recovery) {
        CoreRecovery.locked => CoreUnlock.show(context, account),
        CoreRecovery.lost => startOver(context, account),
        _ => _open(context, account, over: false),
      };

  static Future<void> startOver(BuildContext context, CoreAccount account) =>
      _open(context, account, over: true);

  static Future<void> _open(
    BuildContext context,
    CoreAccount account, {
    required bool over,
  }) async {
    final key = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (_) => _Pane(account: account, over: over),
    );
    if (key == null || !context.mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => CoreKeyPage(account: account, recoveryKey: key),
      ),
    );
  }
}

class _Pane extends StatefulWidget {
  final CoreAccount account;
  final bool over;
  const _Pane({required this.account, required this.over});

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  final _password = TextEditingController();
  late bool _over = widget.over;
  bool _asks = false, _busy = false;
  String? _problem;

  CoreKeys get _keys => widget.account.keys;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy || (_asks && _password.text.isEmpty)) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final key = _over
          ? await _keys.startOver(
              password: _asks ? _password.text : null,
              // some servers want it approved on their own page
              open: (page) => launchUrl(
                page,
                mode: LaunchMode.externalApplication,
              ),
            )
          : _keys.recovery == CoreRecovery.ready
          ? await _keys.change()
          : await _keys.create();
      if (mounted) Navigator.of(context).pop(key);
    } catch (e) {
      if (!mounted) return;
      final kind = CoreProblem.from(e).kind;
      setState(() {
        _busy = false;
        if (kind == CoreTrouble.needsPassword) {
          _asks = true;
        } else {
          _problem = _asks && kind == CoreTrouble.wrongPassword
              ? "That isn't your password."
              : coreSay(e, chat: true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _keys.recovery == CoreRecovery.ready;
    final problem = _problem;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: VibeHeroIcon(
                _over ? KeeprIcons.restart_alt : KeeprIcons.key,
                size: 60,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _over ? 'Start over?' : 'Recovery key',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _over
                  ? 'You get new keys. Older messages that are on none of your '
                        'devices stay locked for good, your other devices '
                        'have to be unlocked again, and people are told that '
                        'your keys changed.'
                  : ready
                  ? 'It opens your older messages on a new phone. With a new '
                        'one, the old one stops working.'
                  : 'It opens your older messages on a new phone. Without it '
                        "they're lost when this one is.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: VibeSettingsStyle.text2(context),
              ),
            ),
            if (_asks) ...[
              const SizedBox(height: 18),
              TextField(
                controller: _password,
                autofocus: true,
                obscureText: true,
                onSubmitted: (_) => _go(),
                decoration: vibeFieldDecoration(
                  context,
                  hint: 'Your password',
                  errorText: problem,
                ),
              ),
            ] else if (problem != null) ...[
              const SizedBox(height: 14),
              Text(
                problem,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 22),
            VibeButton(
              label: _over
                  ? 'Start over'
                  : ready
                  ? 'Make a new key'
                  : 'Make a key',
              destructive: _over,
              loading: _busy,
              onPressed: _go,
            ),
            const SizedBox(height: 8),
            VibeButton(
              label: 'Cancel',
              tonal: true,
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
            ),
            if (!_over && ready)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _over = true;
                        _problem = null;
                      }),
                child: const Text('Start over'),
              ),
          ],
        ),
      ),
    );
  }
}

/// The new key, to be put somewhere safe. Laid out like today's page.
class CoreKeyPage extends StatefulWidget {
  final CoreAccount account;
  final String recoveryKey;
  const CoreKeyPage({
    required this.account,
    required this.recoveryKey,
    super.key,
  });

  @override
  State<CoreKeyPage> createState() => _CoreKeyPageState();
}

class _CoreKeyPageState extends State<CoreKeyPage> {
  static const _store = FlutterSecureStorage();
  bool _saved = false, _filed = false, _here = false;
  String get _place => 'ssss_recovery_key_${widget.account.id}';

  @override
  void initState() {
    super.initState();
    // the one kept from before no longer fits
    unawaited(_store.delete(key: _place).then((_) {}, onError: (_) {}));
  }

  Future<void> _keep(bool on) async {
    try {
      on
          ? await _store.write(key: _place, value: widget.recoveryKey)
          : await _store.delete(key: _place);
      if (mounted) setState(() => _here = on);
    } catch (_) {
      // it can't be kept here: the switch stays off
    }
  }

  Future<void> _file() async {
    final day = DateTime.now().toIso8601String().substring(0, 10);
    final to = await FilePicker.saveFile(
      fileName: 'Keepr-Recovery-Key-$day.txt',
      bytes: utf8.encode(widget.recoveryKey),
    );
    if (to != null && mounted) setState(() => _filed = true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tall = FilledButton.styleFrom(minimumSize: const Size.fromHeight(50));
    // four groups a line, easier to copy by hand
    final groups = widget.recoveryKey.split(RegExp(r'\s+'));
    final lines = [
      for (var i = 0; i < groups.length; i += 4)
        groups.skip(i).take(4).join(' '),
    ].join('\n');
    return PopScope(
      // not away by a stray swipe: it's shown only once
      canPop: _saved,
      child: Scaffold(
        backgroundColor: VibeLight.page(
        context,
        VibeSettingsStyle.page(context),
      ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                children: [
                  const Center(child: VibeHeroIcon(KeeprIcons.key, size: 76)),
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
                  Text(
                    'It opens your older messages on a new phone. Keep it '
                    'where only you can reach it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 20,
                    ),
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
                        child: FilledButton.tonalIcon(
                          style: tall,
                          icon: const Icon(KeeprIcons.copy, size: 20),
                          label: const Text('Copy'),
                          onPressed: () => VibeShare.share(
                            widget.recoveryKey,
                            context,
                            copyOnly: true,
                          ),
                        ),
                      ),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          style: tall,
                          icon: Icon(
                            _filed
                                ? KeeprIcons.check
                                : KeeprIcons.save_alt,
                            size: 20,
                          ),
                          label: const Text('Save to files'),
                          onPressed: _file,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  VibeSwitchRow(
                    title: 'Keep it on this phone',
                    value: _here,
                    onChanged: _keep,
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _saved,
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    onChanged: (v) {
                      VibeHaptics.selection();
                      setState(() => _saved = v == true);
                    },
                    title: const Text("I've saved it somewhere safe"),
                  ),
                  const SizedBox(height: 16),
                  VibeButton(
                    label: 'Continue',
                    onPressed: _saved
                        ? () => Navigator.of(context).pop()
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
