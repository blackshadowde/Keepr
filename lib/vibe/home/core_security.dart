// SPDX-License-Identifier: AGPL-3.0-or-later

// Privacy, keys and the account itself on the new engine. Settings that
// belong to the phone alone (app lock, screenshots) are in today's Settings.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_server.dart';
import 'package:vibe/utils/beautify_string_extension.dart';
import 'package:vibe/vibe/home/core_devices.dart';
import 'package:vibe/vibe/home/core_key_file.dart';
import 'package:vibe/vibe/home/core_notify.dart' show CoreWaiting;
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_recovery.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_privacy.dart' show VibePrivacy;
import 'package:vibe/vibe/vibe_security_ui.dart'
    show VibeButton, vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';

const _red = Color(0xFFDA373C);

/// Does [work], and asks for the password when the server wants it. False
/// when it didn't happen.
Future<bool> _proven(
  BuildContext context,
  CoreAccount account, {
  required String button,
  required Future<void> Function(String? password) work,
}) async {
  try {
    await work(null);
    return true;
  } catch (e) {
    if (!context.mounted) return false;
    switch (CoreProblem.from(e).kind) {
      case CoreTrouble.needsPassword:
        return CorePasswordPane.ask(context, button: button, work: work);
      case CoreTrouble.elsewhere:
        await coreElsewhere(context, account);
      default:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(coreSay(e, chat: true))));
    }
    return false;
  }
}

class CoreSecurityPage extends StatefulWidget {
  final CoreAccount account;

  /// The account was closed: leaves this phone too.
  final VoidCallback onEnded;
  const CoreSecurityPage({
    required this.account,
    required this.onEnded,
    super.key,
  });

  static void open(
    BuildContext context,
    CoreAccount account, {
    required VoidCallback onEnded,
  }) => openCorePage(
    context,
    (_) => CoreSecurityPage(account: account, onEnded: onEnded),
  );

  @override
  State<CoreSecurityPage> createState() => _CoreSecurityPageState();
}

class _CoreSecurityPageState extends State<CoreSecurityPage> {
  int? _blocked;
  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    unawaited(_count());
  }

  Future<void> _count() async {
    try {
      final n = (await _account.blocked()).length;
      if (mounted) setState(() => _blocked = n);
    } catch (_) {
      // the row does without the number
    }
  }

  Widget _switch(
    IconData icon,
    String title,
    AppSettings<bool> setting, [
    void Function(bool on)? then,
  ]) => VibeSwitchRow(
    icon: icon,
    title: title,
    value: setting.value,
    onChanged: (on) async {
      await setting.setItem(on);
      then?.call(on);
      if (mounted) setState(() {});
    },
  );

  /// Who sees your status and local time.
  Future<void> _audience() async {
    final to = await corePane<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading('Status and local time'),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              for (final (key, words) in const [
                ('everyone', 'Everyone I chat with'),
                ('picked', 'People I pick'),
                ('nobody', 'Nobody'),
              ])
                VibeSettingsRow(
                  title: words,
                  chevron: false,
                  trailing: AppSettings.vibeStatusAudience.value == key
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(ctx).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, key),
                ),
            ],
          ),
        ],
      ),
    );
    if (to == null || !mounted) return;
    if (to == 'picked' && !await _people()) return;
    await AppSettings.vibeStatusAudience.setItem(to);
    _account.statuses.soon(Duration.zero);
    if (mounted) setState(() {});
  }

  Future<bool> _people() async {
    final picked = {
      ...AppSettings.vibeStatusAllowed.value
          .split(',')
          .where((s) => s.isNotEmpty),
    };
    final all = [
      for (final c in _account.chats.all)
        if (c.direct && !c.invited && c.person != null) c,
    ];
    final ok = await corePane<bool>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, again) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            coreHeading('Who sees them'),
            for (final c in all)
              CheckboxListTile(
                value: picked.contains(c.person),
                secondary: CorePicture(
                  account: _account,
                  url: c.picture,
                  name: c.name,
                  size: 36,
                  corner: 18,
                ),
                title: Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onChanged: (v) => again(
                  () => v == true
                      ? picked.add(c.person!)
                      : picked.remove(c.person),
                ),
              ),
            const SizedBox(height: 12),
            VibeButton(
              label: 'Done',
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return false;
    await AppSettings.vibeStatusAllowed.setItem(picked.join(','));
    return true;
  }

  Future<void> _publicKeys() => corePane<void>(
    context,
    (ctx) => FutureBuilder(
      future: _account.publicKeys(),
      builder: (ctx, got) {
        final keys = got.data;
        Widget one(String title, String? key) => VibeSettingsGroup(
          title: title,
          rows: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: SelectableText(
                key == null ? 'None yet' : key.beautified.trim(),
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.6,
                  letterSpacing: .6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            coreHeading('Public keys'),
            if (got.connectionState != ConnectionState.done)
              const Center(child: CircularProgressIndicator())
            else ...[
              one('Your account', keys?.account),
              one('This device', keys?.device),
            ],
          ],
        );
      },
    ),
  );

  /// Asks twice: a question, then the account's name typed out.
  Future<void> _end() async {
    final name = TextEditingController();
    final sure = await corePane<bool>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, again) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            coreHeading('Close your account?'),
            Text(
              "This can't be undone. You leave every chat, nobody can sign in "
              'with this account again, and its name stays taken.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: VibeSettingsStyle.text2(ctx),
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: name,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => again(() {}),
              decoration: vibeFieldDecoration(ctx, hint: _account.id),
            ),
            const SizedBox(height: 14),
            VibeButton(
              label: 'Close account',
              destructive: true,
              onPressed: name.text.trim() == _account.id
                  ? () => Navigator.pop(ctx, true)
                  : null,
            ),
            const SizedBox(height: 8),
            VibeButton(
              label: 'Cancel',
              tonal: true,
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
    if (sure != true || !mounted) return;
    if (await _proven(
          context,
          _account,
          button: 'Close account',
          work: (p) => _account.end(password: p),
        ) &&
        mounted) {
      final ended = widget.onEnded;
      Navigator.of(context).pop();
      ended();
    }
  }

  @override
  Widget build(BuildContext context) => VibeTitledPage(
    title: 'Security',
    children: [
      VibeSettingsGroup(
        title: 'Privacy',
        rows: [
          _switch(
            Icons.keyboard_rounded,
            'Show when I type',
            AppSettings.sendTypingNotifications,
          ),
          _switch(
            Icons.done_all_rounded,
            "Show when I've read",
            AppSettings.sendPublicReadReceipts,
            (on) => _account.openly = on,
          ),
          _switch(
            Icons.link_rounded,
            'Link previews',
            AppSettings.vibeLinkPreviews,
          ),
          _switch(
            Icons.add_link_rounded,
            'Link previews in encrypted chats',
            AppSettings.vibeLinkPreviewsEncrypted,
          ),
          VibeSettingsRow(
            icon: Icons.mood_rounded,
            title: 'Status and local time',
            value: VibePrivacy.audienceLabel(),
            onTap: _audience,
          ),
          VibeSettingsRow(
            icon: Icons.block_rounded,
            title: 'Blocked people',
            value: _blocked == null || _blocked == 0 ? null : '$_blocked',
            onTap: () => openCorePage(
              context,
              (_) => CoreBlockedPage(account: _account, onChanged: _count),
            ),
          ),
        ],
      ),
      VibeSettingsGroup(
        title: 'Encryption',
        rows: [
          VibeSettingsRow(
            icon: Icons.key_rounded,
            title: 'Recovery key',
            onTap: () => CoreRecoveryPane.show(context, _account),
          ),
          VibeSettingsRow(
            icon: Icons.description_rounded,
            title: 'Key file',
            onTap: () => CoreKeyFilePane.show(context, _account),
          ),
          VibeSettingsRow(
            icon: Icons.fingerprint_rounded,
            title: 'Public keys',
            onTap: _publicKeys,
          ),
          _switch(
            Icons.shield_rounded,
            'Strict encryption for new chats',
            AppSettings.vibeStrictNew,
            (on) => _account.strictly = on,
          ),
          _switch(
            Icons.enhanced_encryption_rounded,
            'Quantum-safe direct chats (beta)',
            AppSettings.vibePqDirect,
            (_) => VibePq.changed.value++,
          ),
        ],
      ),
      VibeSettingsGroup(
        title: 'Account',
        rows: [
          VibeSettingsRow(
            icon: Icons.password_rounded,
            title: 'Change password',
            onTap: () => CorePasswordPane.show(context, _account),
          ),
          VibeSettingsRow(
            icon: Icons.mail_outline_rounded,
            title: 'Email addresses',
            onTap: () => openCorePage(
              context,
              (_) => CoreEmailPage(account: _account),
            ),
          ),
          VibeSettingsRow(
            icon: Icons.delete_outline_rounded,
            title: 'Close account',
            color: _red,
            chevron: false,
            onTap: _end,
          ),
        ],
      ),
      const SizedBox(height: 24),
    ],
  );
}

/// People whose messages and invites don't reach you.
class CoreBlockedPage extends StatefulWidget {
  final CoreAccount account;
  final VoidCallback? onChanged;
  const CoreBlockedPage({required this.account, this.onChanged, super.key});

  @override
  State<CoreBlockedPage> createState() => _CoreBlockedPageState();
}

class _CoreBlockedPageState extends State<CoreBlockedPage> {
  final _words = TextEditingController();
  List<String>? _all;
  Object? _problem;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final all = [...await widget.account.blocked()]..sort();
      widget.onChanged?.call();
      if (mounted) setState(() {
        _all = all;
        _problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  Future<void> _block() async {
    final words = _words.text.trim();
    if (words.isEmpty) return;
    final id = normalizeHandle(words);
    if (id == null || id == widget.account.id) {
      setState(() => _wrong = 'Type an address like @name:server.org');
      return;
    }
    setState(() => _wrong = null);
    if (await coreTry(context, () => widget.account.block(id, true))) {
      _words.clear();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return VibeTitledPage(
      title: 'Blocked people',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _words,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _block(),
            decoration: vibeFieldDecoration(
              context,
              hint: '@name:server.org',
              errorText: _wrong,
            ).copyWith(
              suffixIcon: IconButton(
                tooltip: 'Block',
                icon: const Icon(Icons.block_rounded),
                onPressed: _block,
              ),
            ),
          ),
        ),
        if (all == null)
          CoreWaiting(problem: _problem, again: _load)
        else if (all.isNotEmpty)
          VibeCard(
            children: [
              for (final id in all)
                _Blocked(
                  key: ValueKey(id),
                  account: widget.account,
                  id: id,
                  onFree: () async {
                    await coreTry(
                      context,
                      () => widget.account.block(id, false),
                    );
                    await _load();
                  },
                ),
            ],
          ),
      ],
    );
  }
}

class _Blocked extends StatefulWidget {
  final CoreAccount account;
  final String id;
  final VoidCallback onFree;
  const _Blocked({
    required this.account,
    required this.id,
    required this.onFree,
    super.key,
  });

  @override
  State<_Blocked> createState() => _BlockedState();
}

class _BlockedState extends State<_Blocked> {
  CorePerson? _who;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.account.person(widget.id).then((p) {
        if (mounted) setState(() => _who = p);
      }, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plain = VibeNameStyle.plain(_who?.name ?? '').trim();
    final name = plain.isEmpty ? formatDisplayHandle(widget.id) : plain;
    return VibeSettingsRow(
      leading: CorePicture(
        account: widget.account,
        url: _who?.picture,
        name: name,
        size: 38,
        corner: 19,
      ),
      title: name,
      chevron: false,
      trailing: TextButton(
        onPressed: widget.onFree,
        child: const Text('Unblock'),
      ),
    );
  }
}

/// Where the server can write to when the password is lost.
class CoreEmailPage extends StatefulWidget {
  final CoreAccount account;
  const CoreEmailPage({required this.account, super.key});

  @override
  State<CoreEmailPage> createState() => _CoreEmailPageState();
}

class _CoreEmailPageState extends State<CoreEmailPage> {
  List<CoreAddress>? _all;
  Object? _problem;
  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final all = await _account.addresses();
      if (mounted) setState(() {
        _all = all;
        _problem = null;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  static String _secret() {
    final r = Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  Future<void> _add() async {
    final words = TextEditingController();
    final email = await corePane<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading('Add an email'),
          TextField(
            controller: words,
            autofocus: true,
            autocorrect: false,
            keyboardType: TextInputType.emailAddress,
            onSubmitted: (v) => Navigator.pop(ctx, v),
            decoration: vibeFieldDecoration(ctx, hint: 'you@example.com'),
          ),
          const SizedBox(height: 14),
          VibeButton(
            label: 'Send a link',
            onPressed: () => Navigator.pop(ctx, words.text),
          ),
        ],
      ),
    );
    final to = email?.trim() ?? '';
    if (to.isEmpty || !mounted) return;
    final secret = _secret();
    var sid = '';
    try {
      sid = await _account.writeEmail(to, secret);
    } catch (e) {
      if (!mounted) return;
      if (CoreProblem.from(e).kind == CoreTrouble.elsewhere) {
        return coreElsewhere(context, _account);
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(coreSay(e, chat: true))));
      return;
    }
    // again and again, until the link was opened or it's called off
    while (mounted) {
      final go = await corePane<bool>(
        context,
        (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            coreHeading('Check your email'),
            Text(
              'Open the link we sent to $to, then come back here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: VibeSettingsStyle.text2(ctx),
              ),
            ),
            const SizedBox(height: 18),
            VibeButton(
              label: "I've opened it",
              onPressed: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
            VibeButton(
              label: 'Cancel',
              tonal: true,
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
      if (await _proven(
        context,
        _account,
        button: 'Add email',
        work: (p) => _account.addEmail(sid, secret, password: p),
      )) {
        return _load();
      }
    }
  }

  Future<void> _drop(CoreAddress a) async {
    final sure = await corePane<bool>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading('Remove ${a.address}?'),
          VibeButton(
            label: 'Remove',
            destructive: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
          const SizedBox(height: 8),
          VibeButton(
            label: 'Cancel',
            tonal: true,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await coreTry(context, () => _account.dropAddress(a));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return VibeTitledPage(
      title: 'Email addresses',
      children: [
        if (all == null)
          CoreWaiting(problem: _problem, again: _load)
        else
          VibeCard(
            children: [
              for (final a in all)
                VibeSettingsRow(
                  icon: a.phone
                      ? Icons.phone_android_rounded
                      : Icons.mail_outline_rounded,
                  title: a.address,
                  chevron: false,
                  trailing: IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: _red,
                    onPressed: () => _drop(a),
                  ),
                ),
              VibeSettingsRow(
                icon: Icons.add_rounded,
                title: 'Add an email',
                chevron: false,
                onTap: _add,
              ),
            ],
          ),
      ],
    );
  }
}
