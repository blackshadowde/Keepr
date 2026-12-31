// SPDX-License-Identifier: AGPL-3.0-or-later

// The first page on the new engine: create an account or sign in. Laid out
// like today's.
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_sign_up.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/system_proxy.dart';
import 'package:vibe/vibe/home/core_first_asks.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_font.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_qr_sign_in.dart';
import 'package:vibe/vibe/vibe_server_trouble.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_signing_in.dart';
import 'package:vibe/vibe/vibe_terms.dart';

/// The ways into the engine, so that the page can be tried without a server.
class CoreDoors {
  final CorePlace place;
  const CoreDoors(this.place);

  Future<({String address, bool password, bool page})> reach(String server) =>
      CoreAccount.reach(place, server);

  Future<void> make({
    required String address,
    required String name,
    required String password,
    required String email,
    required CoreSignUpAsks asks,
  }) async {
    final up = CoreSignUp(address);
    await up.free(name);
    await up.make(name: name, password: password, email: email, asks: asks);
  }

  Future<CoreAccount> signIn({
    required String server,
    required String name,
    required String password,
    required bool fresh,
    void Function(CoreStep)? onStep,
  }) => CoreAccount.signIn(
    place: place,
    server: server,
    name: name,
    password: password,
    device: PlatformInfos.appDisplayName,
    makeKeys: fresh,
    onStep: onStep,
  );

  Future<CoreAccount> withCode(
    String server,
    String code,
    void Function(CoreStep)? onStep,
  ) => CoreAccount.signInWithCode(
    place: place,
    server: server,
    code: code,
    device: PlatformInfos.appDisplayName,
    onStep: onStep,
  );

  Future<CoreAccount> browser(String server, {required bool create}) {
    const scheme = AppConfig.appSsoUrlScheme;
    return CoreAccount.throughBrowser(
      place: place,
      server: server,
      create: create,
      device: PlatformInfos.appDisplayName,
      app: CoreAppCard(
        name: AppSettings.applicationName.value,
        site: AppSettings.website.value,
        logo: AppSettings.logoUrl.value,
        terms: AppSettings.tos.value,
        privacy: AppSettings.privacyPolicy.value,
        back: '${scheme.toLowerCase()}:/login',
      ),
      open: (page) async {
        try {
          return await FlutterWebAuth2.authenticate(
            url: page.toString(),
            callbackUrlScheme: scheme.toLowerCase(),
            options: const FlutterWebAuth2Options(useWebview: true),
          );
        } on PlatformException catch (e) {
          throw CoreProblem(CoreTrouble.cancelled, e.code);
        }
      },
    );
  }
}

class CoreFirstPage extends StatefulWidget {
  final CoreDoors doors;

  /// Someone is in. [fresh]: a brand new account.
  final void Function(CoreAccount account, {required bool fresh}) onIn;

  /// A line above everything else.
  final String? note;
  const CoreFirstPage({
    required this.doors,
    required this.onIn,
    this.note,
    super.key,
  });

  /// What a server is called.
  static String pretty(String server) {
    final h = _host(server);
    if (h.isEmpty || h == 'matrix.org') return 'Matrix.org';
    return h.endsWith('unredacted.org') ? 'Unredacted' : h;
  }

  static String _host(String server) {
    final h = Uri.tryParse(server)?.host ?? '';
    return h.isEmpty ? server : h;
  }

  @override
  State<CoreFirstPage> createState() => _CoreFirstPageState();
}

class _CoreFirstPageState extends State<CoreFirstPage> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _again = TextEditingController();
  final _email = TextEditingController();
  bool _creating = true, _agreed = VibeTerms.accepted, _shown = false;

  /// What it's doing; null when it waits for you.
  String? _busy;
  String? _error;
  late String _server = AppSettings.presetHomeserver.value.isNotEmpty
      ? AppSettings.presetHomeserver.value
      : AppSettings.defaultHomeserver.value;

  @override
  void dispose() {
    for (final c in [_user, _pass, _again, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Nothing goes ahead until the terms are accepted.
  bool _termsFirst() {
    if (_agreed) return false;
    setState(() => _error = 'Tick the box to accept the terms first');
    return true;
  }

  void _say(String? s) {
    if (mounted) setState(() => _busy = s);
  }

  /// Twice more on a shaky connection, before saying it can't be reached.
  Future<T> _steady<T>(Future<T> Function() work) async {
    for (var i = 0; ; i++) {
      try {
        return await work();
      } on CoreProblem catch (e) {
        if (i >= 2 || e.kind != CoreTrouble.offline) rethrow;
        // a network that was just joined may have its own proxy
        await SystemProxy.refresh();
        await Future<void>.delayed(Duration(milliseconds: 900 * (i + 1)));
      }
    }
  }

  Future<void> _create() async {
    if (_busy != null || _termsFirst()) return;
    final name = _user.text.trim().toLowerCase().replaceFirst('@', '');
    final email = _email.text.trim();
    final wrong = !RegExp(r'^[a-z0-9._=\-/]+$').hasMatch(name)
        ? 'Username can use only a–z, 0–9 and . _ - = /'
        : _pass.text.length < 8
        ? 'Password must be at least 8 characters'
        : _pass.text != _again.text
        ? 'Passwords do not match'
        : email.isNotEmpty &&
              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? "That doesn't look like an email"
        : null;
    setState(() => _error = wrong);
    if (wrong != null) return;
    FocusScope.of(context).unfocus();
    _say('Connecting…');
    try {
      final way = await _steady(() => widget.doors.reach(_server));
      // this server makes accounts on its own website
      if (!way.password && way.page) return await _page(create: true);
      _say('Creating account…');
      if (!mounted) return;
      await widget.doors.make(
        address: way.address,
        name: name,
        password: _pass.text,
        email: email,
        asks: CoreFirstAsks(context, CoreFirstPage.pretty(_server)),
      );
      _say('Signing in…');
      final account = await _steady(
        () => widget.doors.signIn(
          server: _server,
          name: name,
          password: _pass.text,
          fresh: true,
        ),
      );
      TextInput.finishAutofillContext();
      if (!mounted) return await account.close();
      widget.onIn(account, fresh: true);
    } catch (e) {
      _failed(e);
    } finally {
      _say(null);
    }
  }

  void _failed(Object e) {
    if (!mounted) return;
    final kind = CoreProblem.from(e).kind;
    setState(
      () => _error = kind == CoreTrouble.cancelled ? null : coreSay(e),
    );
  }

  Future<void> _signIn() async {
    if (_busy != null || _termsFirst()) return;
    final name = _user.text.trim(), password = _pass.text;
    if (name.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your username and password');
      return;
    }
    // "@you:server" signs in there, whatever is picked above
    final full = RegExp(r'^@[^:\s]+:(\S+)$').firstMatch(name);
    if (full != null) _server = full.group(1)!;
    await _run(
      'Checking your password',
      (onStep) => _steady(
        () => widget.doors.signIn(
          server: _server,
          name: name,
          password: password,
          fresh: false,
          onStep: onStep,
        ),
      ),
    );
  }

  Future<void> _scan() async {
    if (_busy != null || _termsFirst()) return;
    final uri = await VibeQrSignIn.scan(context);
    final hs = uri?.queryParameters['hs'], code = uri?.queryParameters['token'];
    if (hs == null || code == null || !mounted) return;
    _server = hs;
    await _run(
      'Signing in with your code',
      (onStep) => widget.doors.withCode(hs, code, onStep),
      wrong: "Couldn't sign in with that code",
    );
  }

  /// The signing-in screen: each step, then your picture, or why it failed.
  Future<void> _run(
    String second,
    Future<CoreAccount> Function(void Function(CoreStep)) work, {
    String? wrong,
  }) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = 'Logging in…';
      _error = null;
    });
    final nav = Navigator.of(context);
    final run = VibeSigningIn.show(context)
      ..say(1, 'Finding your server', CoreFirstPage._host(_server));
    try {
      final account = await work((s) {
        if (s == CoreStep.serverFound) run.say(2, second);
      });
      TextInput.finishAutofillContext();
      CorePerson? me;
      try {
        me = await account.me().timeout(const Duration(seconds: 4));
      } catch (_) {
        // the name from the address will do
      }
      final plain = VibeNameStyle.plain(me?.name ?? '').trim();
      final name = plain.isEmpty
          ? account.id.substring(1).split(':').first
          : plain;
      await run.greet(
        name,
        (size) => CorePicture(
          account: account,
          url: me?.picture,
          name: name,
          size: size,
          corner: size / 2,
        ),
      );
      if (!mounted) return await account.close();
      nav.pop();
      widget.onIn(account, fresh: false);
    } catch (e) {
      final kind = CoreProblem.from(e).kind;
      // no internet, or only this server that the network doesn't let through
      final why = kind == CoreTrouble.offline
          ? await VibeServerTrouble.of(
              TimeoutException('$e'),
              _server.replaceFirst(RegExp('^https?://'), ''),
            )
          : null;
      await run.fail(
        why?.title ?? wrong ?? coreSay(e),
        kind == CoreTrouble.wrongPassword
            ? 'Your account is safe. Nothing was changed.'
            : kind == CoreTrouble.offline
            ? why!.detail
            : '',
      );
      if (mounted) nav.pop();
      _failed(e);
    } finally {
      _say(null);
    }
  }

  /// The server's own page, in the browser.
  Future<void> _page({required bool create, String? server}) async {
    if (_termsFirst()) return;
    if (server != null) _server = server;
    setState(() {
      _busy = 'Waiting for the page…';
      _error = null;
    });
    try {
      final account = await widget.doors.browser(_server, create: create);
      if (!mounted) return await account.close();
      widget.onIn(account, fresh: create);
    } catch (e) {
      _failed(e);
    } finally {
      _say(null);
    }
  }

  Future<void> _pickServer() async {
    final to = await CoreServerPane.show(
      context,
      CoreFirstPage._host(_server),
    );
    if (to != null && to.isNotEmpty && mounted) setState(() => _server = to);
  }

  @override
  Widget build(BuildContext context) {
    final bg = VibeSettingsStyle.page(context);
    final field = VibeSettingsStyle.card(context);
    final text = VibeSettingsStyle.text(context);
    final muted = VibeSettingsStyle.text2(context);
    final accent = VibeSettingsStyle.accent;
    final busy = _busy != null;

    Widget label(String t, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            t,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          ?trailing,
        ],
      ),
    );

    Widget box(
      TextEditingController c,
      String hint, {
      bool secret = false,
      bool eye = false,
      TextInputType? keyboard,
      VoidCallback? go,
      String? fill,
    }) => TextField(
      controller: c,
      enabled: !busy,
      autofillHints: [?fill],
      obscureText: secret && !_shown,
      autocorrect: false,
      enableSuggestions: !secret,
      keyboardType: keyboard,
      textInputAction: go == null ? TextInputAction.next : TextInputAction.done,
      onSubmitted: go == null ? null : (_) => go(),
      style: TextStyle(color: text, fontSize: 15.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 15, color: muted),
        isDense: true,
        filled: true,
        fillColor: field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
        suffixIcon: eye
            ? IconButton(
                tooltip: _shown ? 'Hide password' : 'Show password',
                icon: Icon(
                  _shown
                      ? KeeprIcons.visibility_off
                      : KeeprIcons.visibility,
                  size: 20,
                  color: muted,
                ),
                onPressed: () => setState(() => _shown = !_shown),
              )
            : null,
      ),
    );

    TextSpan link(String t, {bool privacy = false}) => TextSpan(
      text: t,
      style: TextStyle(color: accent, fontWeight: FontWeight.w600),
      recognizer: TapGestureRecognizer()
        ..onTap = () => VibeTerms.show(context, privacy: privacy),
    );

    return AutofillGroup(
      child: Scaffold(
        backgroundColor: VibeLight.page(context, bg),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Navigator.of(context).canPop()
                          ? IconButton(
                              tooltip: 'Back',
                              onPressed: busy
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              icon: const Icon(KeeprIcons.arrow_back),
                            )
                          : const SizedBox.shrink(),
                      // the server, small, at the top right
                      Material(
                        color: field,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: busy ? null : _pickServer,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(KeeprIcons.dns, size: 15, color: muted),
                                const SizedBox(width: 6),
                                Text(
                                  CoreFirstPage.pretty(_server),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: text,
                                  ),
                                ),
                                Icon(
                                  KeeprIcons.keyboard_arrow_down,
                                  size: 18,
                                  color: muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        'assets/logo/mini/logo_mini.png',
                        width: 56,
                        height: 56,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _creating ? 'Create your account' : 'Welcome back',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: text,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.note ??
                        (_creating
                            ? 'Free and end-to-end encrypted. No phone number '
                                  'needed.'
                            : 'Log in with your Matrix account.'),
                    style: TextStyle(fontSize: 14.5, color: muted),
                  ),
                  const SizedBox(height: 10),
                  if (_creating) ...[
                    label('Username'),
                    box(
                      _user,
                      'Pick a username',
                      fill: AutofillHints.newUsername,
                    ),
                    label('Password'),
                    box(
                      _pass,
                      'At least 8 characters',
                      secret: true,
                      eye: true,
                      fill: AutofillHints.newPassword,
                    ),
                    const SizedBox(height: 8),
                    box(_again, 'Repeat password', secret: true),
                    label('Email'),
                    box(
                      _email,
                      'you@example.com',
                      keyboard: TextInputType.emailAddress,
                      go: _create,
                      fill: AutofillHints.email,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        "If the server wants one, we'll send a link to confirm "
                        'your account.',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ),
                  ] else ...[
                    label('Username or email'),
                    box(
                      _user,
                      'username or @you:server',
                      keyboard: TextInputType.emailAddress,
                      fill: AutofillHints.username,
                    ),
                    label(
                      'Password',
                      trailing: GestureDetector(
                        onTap: () => launchUrl(
                          Uri.parse(
                            'https://app.element.io/#/forgot_password',
                          ),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: Text(
                          'Forgot?',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                    box(
                      _pass,
                      'Your password',
                      secret: true,
                      eye: true,
                      go: _signIn,
                      fill: AutofillHints.password,
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFFDA373C),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _agreed,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          onChanged: busy
                              ? null
                              : (v) {
                                  setState(() {
                                    _agreed = v == true;
                                    _error = null;
                                  });
                                  VibeTerms.accept(_agreed);
                                },
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.35,
                                color: muted,
                              ),
                              children: [
                                const TextSpan(text: "I accept Keepr's "),
                                link('Terms of use'),
                                const TextSpan(text: ' and '),
                                link('Privacy policy', privacy: true),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: busy ? null : (_creating ? _create : _signIn),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: accent.withValues(alpha: .5),
                        disabledForegroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: TextStyle(
                          fontFamily: VibeFont.family,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: busy
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              spacing: 10,
                              children: [
                                const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    _busy!,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          : Text(_creating ? 'Create account' : 'Log in'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // through matrix.org's own account page
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => _page(
                              create: _creating,
                              server: 'matrix.org',
                            ),
                      icon: const Text(
                        'G',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF4285F4),
                        ),
                      ),
                      label: Text(
                        'Continue with Google',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: muted.withValues(alpha: .4)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  if (!_creating)
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        // signed in on another phone: scan the code it shows
                        TextButton.icon(
                          onPressed: busy ? null : _scan,
                          icon: Icon(
                            KeeprIcons.qr_code_scanner,
                            size: 18,
                            color: muted,
                          ),
                          label: Text(
                            'Scan QR code',
                            style: TextStyle(fontSize: 13.5, color: muted),
                          ),
                        ),
                        TextButton(
                          onPressed: busy ? null : () => _page(create: false),
                          child: Text(
                            "Use the server's login page",
                            style: TextStyle(fontSize: 13.5, color: muted),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              _creating = !_creating;
                              _error = null;
                            }),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: _creating
                                  ? 'Already have an account? '
                                  : 'New to Keepr? ',
                              style: TextStyle(color: muted),
                            ),
                            TextSpan(
                              text: _creating ? 'Log in' : 'Create an account',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 14.5),
                      ),
                    ),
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
