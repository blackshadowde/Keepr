// SPDX-License-Identifier: AGPL-3.0-or-later

// Where the account is signed in, and its password.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_server.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/home/core_confirm_pane.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_security_ui.dart'
    show VibeButton, vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';

const _red = Color(0xFFDA373C);

/// A pane of its own: a title, then what's asked for.
Future<T?> corePane<T>(BuildContext context, WidgetBuilder inside) =>
    showVibeSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: inside(ctx),
        ),
      ),
    );

Widget coreHeading(String words) => Padding(
  padding: const EdgeInsets.only(bottom: 18),
  child: Text(
    words,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
  ),
);

/// Opens the server's own page for this, where it has one.
Future<void> coreElsewhere(BuildContext context, CoreAccount account) async {
  final messenger = ScaffoldMessenger.of(context);
  Uri? at;
  try {
    at = await account.accountPage();
  } catch (_) {}
  if (at != null &&
      await launchUrl(at, mode: LaunchMode.inAppBrowserView)) {
    return;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        coreSay(const CoreProblem(CoreTrouble.elsewhere, ''), chat: true),
      ),
    ),
  );
}

class CoreDevicesPage extends StatefulWidget {
  final CoreAccount account;
  const CoreDevicesPage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) => openCorePage(
    context,
    (_) => CoreDevicesPage(account: account),
  );

  @override
  State<CoreDevicesPage> createState() => _CoreDevicesPageState();
}

class _CoreDevicesPageState extends State<CoreDevicesPage> {
  List<CoreSignIn>? _all;
  Object? _problem;
  bool _busy = false;
  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final all = await _account.signIns();
      if (mounted) {
        setState(() {
          _all = all;
          _problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  static IconData _icon(CoreSignIn d) {
    final n = (d.name ?? '').toLowerCase();
    bool has(List<String> w) => w.any(n.contains);
    return has(['pad', 'tab'])
        ? KeeprIcons.tablet_android
        : has(['web', 'firefox', 'chrome', 'safari', 'http'])
        ? KeeprIcons.language
        : has(['windows', 'mac', 'linux', 'desktop'])
        ? KeeprIcons.laptop
        : KeeprIcons.smartphone;
  }

  Future<void> _confirm() async {
    await CoreConfirmPane.show(context, _account, ask: true);
    await _load();
  }

  Future<void> _rename(CoreSignIn d) async {
    final words = TextEditingController(text: d.name);
    final name = await corePane<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading('Name this device'),
          TextField(
            controller: words,
            autofocus: true,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (v) => Navigator.pop(ctx, v),
            decoration: vibeFieldDecoration(ctx, hint: 'Name'),
          ),
          const SizedBox(height: 8),
          VibeButton(
            label: 'Save',
            onPressed: () => Navigator.pop(ctx, words.text),
          ),
        ],
      ),
    );
    final to = name?.trim() ?? '';
    if (to.isEmpty || to == d.name || !mounted) return;
    if (await coreTry(context, () => _account.renameSignIn(d.id, to))) {
      await _load();
    }
  }

  /// Asks first, and for the password when the server wants it.
  Future<void> _end(List<CoreSignIn> which) async {
    final sure = await corePane<bool>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(
            which.length == 1
                ? 'Sign out ${which.single.name ?? 'this device'}?'
                : 'Sign out ${which.length} devices?',
          ),
          VibeButton(
            label: 'Sign out',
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
    final ids = [for (final d in which) d.id];
    setState(() => _busy = true);
    try {
      await _account.endSignIns(ids);
    } catch (e) {
      if (!mounted) return;
      switch (CoreProblem.from(e).kind) {
        case CoreTrouble.needsPassword:
          final ok = await corePane<bool>(
            context,
            (_) => _Password(
              title: 'Your password',
              button: 'Sign out',
              work: (p) => _account.endSignIns(ids, password: p),
            ),
          );
          if (ok != true) return _calm();
        case CoreTrouble.elsewhere:
          await coreElsewhere(context, _account);
        default:
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(coreSay(e, chat: true))));
          return _calm();
      }
    }
    if (!mounted) return;
    VibeHaptics.medium();
    await _load();
    _calm();
  }

  void _calm() {
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _tap(CoreSignIn d) async {
    final pick = await corePane<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(d.name ?? d.id),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.edit,
                title: 'Rename',
                chevron: false,
                onTap: () => Navigator.pop(ctx, 'name'),
              ),
              if (!d.confirmed)
                VibeSettingsRow(
                  icon: KeeprIcons.verified_user,
                  title: 'Confirm',
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, 'confirm'),
                ),
              if (!d.here)
                VibeSettingsRow(
                  icon: KeeprIcons.logout,
                  title: 'Sign out',
                  color: _red,
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, 'end'),
                ),
            ],
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (pick) {
      case 'name':
        await _rename(d);
      case 'confirm':
        await _confirm();
      case 'end':
        await _end([d]);
    }
  }

  Widget _row(CoreSignIn d) => VibeSettingsRow(
    icon: _icon(d),
    title: d.name?.trim().isNotEmpty == true ? d.name! : d.id,
    value: !d.confirmed
        ? 'Not confirmed'
        : d.here
        ? null
        : d.seen?.localizedTimeShort(context),
    valueColor: d.confirmed ? null : Theme.of(context).colorScheme.error,
    chevron: false,
    onTap: () => _tap(d),
  );

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final others = [...?all?.where((d) => !d.here)];
    return VibeTitledPage(
      title: 'Devices',
      children: [
        if (all == null)
          Padding(
            padding: const EdgeInsets.all(48),
            child: Center(
              child: _problem == null
                  ? const CircularProgressIndicator()
                  : Column(
                      children: [
                        Text(coreSay(_problem!, chat: true)),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          onPressed: () {
                            setState(() => _problem = null);
                            unawaited(_load());
                          },
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
            ),
          )
        else ...[
          if (_busy) const LinearProgressIndicator(),
          const VibeSectionLabel('This device'),
          VibeCard(children: [for (final d in all.where((d) => d.here)) _row(d)]),
          if (others.isNotEmpty) ...[
            const VibeSectionLabel('Other devices'),
            VibeCard(children: [for (final d in others) _row(d)]),
            VibeCard(
              children: [
                VibeSettingsRow(
                  icon: KeeprIcons.logout,
                  title: 'Sign out all other devices',
                  color: _red,
                  chevron: false,
                  onTap: _busy ? null : () => _end(others),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

/// The password, tried right here so a wrong one can be typed again.
class _Password extends StatefulWidget {
  final String title;
  final String button;
  final Future<void> Function(String password) work;
  const _Password({
    required this.title,
    required this.button,
    required this.work,
  });

  @override
  State<_Password> createState() => _PasswordState();
}

class _PasswordState extends State<_Password> {
  final _words = TextEditingController();
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy || _words.text.isEmpty) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.work(_words.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = CoreProblem.from(e).kind == CoreTrouble.wrongPassword
            ? "That isn't your password."
            : coreSay(e, chat: true);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      coreHeading(widget.title),
      TextField(
        controller: _words,
        obscureText: true,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        readOnly: _busy,
        autofillHints: const [AutofillHints.password],
        onSubmitted: (_) => _go(),
        decoration: vibeFieldDecoration(
          context,
          hint: 'Password',
          errorText: _problem,
        ),
      ),
      const SizedBox(height: 16),
      VibeButton(label: widget.button, loading: _busy, onPressed: _go),
    ],
  );
}

/// A new password for the account.
class CorePasswordPane extends StatefulWidget {
  /// Does [work] with the password, once it's right. False when it was
  /// called off.
  static Future<bool> ask(
    BuildContext context, {
    required String button,
    required Future<void> Function(String password) work,
  }) async =>
      await corePane<bool>(
        context,
        (_) => _Password(title: 'Your password', button: button, work: work),
      ) ??
      false;

  final CoreAccount account;
  const CorePasswordPane({required this.account, super.key});

  static Future<void> show(BuildContext context, CoreAccount account) =>
      corePane<void>(context, (_) => CorePasswordPane(account: account));

  @override
  State<CorePasswordPane> createState() => _CorePasswordPaneState();
}

class _CorePasswordPaneState extends State<CorePasswordPane> {
  final _now = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _others = true;
  bool _busy = false;
  String? _nowProblem;
  String? _nextProblem;

  @override
  void dispose() {
    _now.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_busy || _now.text.isEmpty) return;
    final problem = _next.text.length < 8
        ? 'At least 8 letters, numbers or signs.'
        : _next.text != _again.text
        ? "The two new ones aren't the same."
        : null;
    setState(() {
      _nowProblem = null;
      _nextProblem = problem;
      _busy = problem == null;
    });
    if (problem != null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.account.changePassword(
        now: _now.text,
        next: _next.text,
        signOutOthers: _others,
      );
      if (!mounted) return;
      VibeHaptics.medium();
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Password changed')));
    } catch (e) {
      if (!mounted) return;
      final kind = CoreProblem.from(e).kind;
      if (kind == CoreTrouble.elsewhere) {
        Navigator.pop(context);
        return coreElsewhere(messenger.context, widget.account);
      }
      setState(() {
        _busy = false;
        if (kind == CoreTrouble.wrongPassword) {
          _nowProblem = "That isn't your password.";
        } else {
          _nextProblem = coreSay(e, chat: true);
        }
      });
    }
  }

  Widget _field(
    TextEditingController c,
    String hint, {
    String? problem,
    bool fresh = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      readOnly: _busy,
      autofillHints: [
        fresh ? AutofillHints.newPassword : AutofillHints.password,
      ],
      decoration: vibeFieldDecoration(context, hint: hint, errorText: problem),
    ),
  );

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        coreHeading('Change password'),
        _field(_now, 'Password now', problem: _nowProblem, fresh: false),
        _field(_next, 'New password'),
        _field(_again, 'New password again', problem: _nextProblem),
        VibeCard(
          margin: const EdgeInsets.only(top: 4, bottom: 18),
          children: [
            VibeSettingsRow(
              icon: KeeprIcons.devices,
              title: 'Sign out other devices',
              chevron: false,
              trailing: Switch(
                value: _others,
                onChanged: _busy ? null : (v) => setState(() => _others = v),
              ),
            ),
          ],
        ),
        VibeButton(label: 'Change', loading: _busy, onPressed: _go),
      ],
    ),
  );
}
