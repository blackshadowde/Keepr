// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_sign_up.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// The questions a server has before it makes an account.
class CoreFirstAsks extends CoreSignUpAsks {
  final BuildContext _context;

  /// What the server is called.
  final String _server;
  CoreFirstAsks(this._context, this._server);

  static Future<void> _open(Uri url) =>
      launchUrl(url, mode: LaunchMode.inAppBrowserView);

  Future<bool> _yes({
    required String title,
    required Widget content,
    required String yes,
    IconData? icon,
    List<Widget> more = const [],
  }) async {
    if (!_context.mounted) return false;
    return await showVibeDialog<bool>(
          context: _context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            icon: icon == null ? null : Icon(icon, size: 36),
            title: Text(title),
            content: content,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ...more,
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(yes),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<String?> _words(
    String title,
    String message, {
    TextInputType keyboard = TextInputType.text,
  }) async {
    final text = TextEditingController();
    final ok = await _yes(
      title: title,
      yes: 'Continue',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          TextField(
            controller: text,
            autofocus: true,
            keyboardType: keyboard,
            autocorrect: false,
          ),
        ],
      ),
    );
    final words = text.text.trim();
    // the pane still shows it while it slides away
    Future<void>.delayed(const Duration(seconds: 1), text.dispose);
    return ok ? words : null;
  }

  @override
  Future<bool> rules(List<({String name, Uri url})> all) => _yes(
    title: '$_server terms',
    yes: 'I agree',
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Please read and accept the server's policies:"),
        const SizedBox(height: 8),
        for (final l in all)
          TextButton.icon(
            icon: const Icon(KeeprIcons.open_in_new, size: 18),
            label: Text(l.name),
            onPressed: () => _open(l.url),
          ),
      ],
    ),
  );

  @override
  Future<String?> code({required bool again}) => _words(
    'Invite code',
    again
        ? "That code wasn't right. Try again."
        : 'This server needs an invite code.',
  );

  @override
  Future<String?> email() => _words(
    'Email',
    '$_server needs an email to confirm your account.',
    keyboard: TextInputType.emailAddress,
  );

  @override
  Future<bool> confirmed(String email, {required bool again}) => _yes(
    icon: KeeprIcons.mark_email_unread,
    title: again ? 'Not confirmed yet' : 'Check your email',
    yes: "I've confirmed it",
    content: Text(
      'We sent a link to $email.\n\nOpen it, then come back here. Check spam '
      "if you don't see it.",
    ),
  );

  @override
  Future<bool> page(Uri url, {required bool robot}) async {
    await _open(url);
    return _yes(
      title: 'One more step',
      yes: 'Continue',
      content: Text(
        robot
            ? "Show that you're no robot on the page that opened, then come "
                  'back here.'
            : 'Finish the step on the page that opened, then come back here.',
      ),
      more: [
        TextButton(
          onPressed: () => _open(url),
          child: const Text('Open again'),
        ),
      ],
    );
  }
}

/// Which server an account lives on.
abstract class CoreServerPane {
  static const _quick = [
    (
      name: 'matrix.unredacted.org',
      title: 'Unredacted',
      note: 'Recommended · free · sign up right here · 100 MB files',
    ),
    (
      name: 'matrix.org',
      title: 'Matrix.org',
      note: 'Largest server · sign-up opens in the browser',
    ),
    (name: '4d2.org', title: '4d2.org', note: 'Community · 150 MiB files'),
    (name: 'tchncs.de', title: 'tchncs.de', note: 'Community · Germany'),
  ];

  static Future<String?> show(BuildContext context, String now) async {
    final other = TextEditingController();
    final to = await showVibeSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) {
        final muted = VibeSettingsStyle.text2(ctx);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Text(
                      'Choose a server',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(
                      'Your account lives on this server. People on any '
                      'server can chat with each other.',
                      style: TextStyle(fontSize: 13.5, color: muted),
                    ),
                  ),
                  VibeCard(
                    children: [
                      for (final s in _quick)
                        ListTile(
                          title: Text(s.title),
                          subtitle: Text(s.note),
                          trailing: Icon(
                            s.name == now
                                ? KeeprIcons.check_circle
                                : KeeprIcons.circle,
                            size: 22,
                            color: s.name == now
                                ? VibeSettingsStyle.accent
                                : VibeSettingsStyle.line(ctx),
                          ),
                          onTap: () => Navigator.pop(ctx, s.name),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    child: TextField(
                      controller: other,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Other server, e.g. example.com',
                        filled: true,
                        fillColor: VibeSettingsStyle.card(ctx),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: IconButton(
                          tooltip: 'Use this server',
                          icon: const Icon(
                            KeeprIcons.arrow_forward,
                            size: 20,
                          ),
                          onPressed: () =>
                              Navigator.pop(ctx, other.text.trim()),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    Future<void>.delayed(const Duration(seconds: 1), other.dispose);
    return to;
  }
}
