// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:qr_code_scanner_plus/qr_code_scanner_plus.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/vibe_signing_in.dart';
import 'package:vibe/widgets/matrix.dart';

/// Sign in with a QR code between Keepr devices. The phone that's signed in
/// shows a code (a one-time sign-in code from your server, about 2
/// minutes); the new device scans it on the sign-in page.
abstract class VibeQrSignIn {
  /// What the code holds: keepr://login?hs=…&token=…
  static Uri link(Uri homeserver, String token) => Uri(
    scheme: 'keepr',
    host: 'login',
    queryParameters: {'hs': homeserver.toString(), 'token': token},
  );

  /// From a sign-in page: scan the code, then sign in with it, showing the
  /// signing-in screen, and go on to unlocking older messages.
  static Future<void> scanAndSignIn(BuildContext context) async {
    final uri = await scan(context);
    if (uri == null || !context.mounted) return;
    final hs = uri.queryParameters['hs'], token = uri.queryParameters['token'];
    if (hs == null || token == null) return;
    final matrix = Matrix.of(context);
    final run = VibeSigningIn.show(context);
    try {
      final client = await matrix.getLoginClient();
      run.say(1, 'Finding your server', Uri.parse(hs).host);
      await client.checkHomeserver(Uri.parse(hs));
      run.say(2, 'Signing in with your code');
      await client.login(
        LoginType.mLoginToken,
        token: token,
        initialDeviceDisplayName: PlatformInfos.appDisplayName,
      );
      await run.welcome(client);
      if (context.mounted) context.go('/backup');
    } catch (e) {
      Logs().w('Keepr: QR sign-in failed', e);
      await run.fail(
        "Couldn't sign in with that code",
        'It may have run out. Make a new one on your other phone.',
      );
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  /// Opens the camera; returns the sign-in link once it reads one.
  static Future<Uri?> scan(BuildContext context) => Navigator.of(context)
      .push<Uri>(MaterialPageRoute(builder: (_) => const _ScanPage()));
}

/// On the phone that's signed in: the code, how long it works, and how to
/// use it.
class VibeQrShowPage extends StatefulWidget {
  final Client? client;

  /// The new engine's way to make a code; null when it was called off.
  final Future<({Uri link, Duration time})?> Function()? make;
  const VibeQrShowPage({this.client, this.make, super.key})
    : assert(client != null || make != null);

  @override
  State<VibeQrShowPage> createState() => _VibeQrShowPageState();
}

class _VibeQrShowPageState extends State<VibeQrShowPage> {
  Uri? _code;
  DateTime? _until;
  String? _error;
  bool _loading = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _make();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _make() async {
    final client = widget.client, make = widget.make;
    setState(() {
      _loading = true;
      _error = null;
      _code = null;
    });
    try {
      if (make != null || client == null) {
        final got = await make?.call();
        if (got == null) {
          _error = 'Your password is needed to make a code.';
          return;
        }
        _code = got.link;
        _until = DateTime.now().add(got.time);
        return;
      }
      // the server has to allow signing in with another device
      final caps = await client.getCapabilities();
      final allowed = caps.additionalProperties['m.get_login_token'];
      if (allowed is! Map || allowed['enabled'] != true) {
        _error =
            "Your server doesn't allow signing in with another device. Sign "
            'in with your password there instead.';
        return;
      }
      // the server asks for your password first
      final r = await client.uiaRequestBackground(
        (auth) => client.generateLoginToken(auth: auth),
      );
      _code = VibeQrSignIn.link(client.homeserver!, r.loginToken);
      _until = DateTime.now().add(Duration(milliseconds: r.expiresInMs));
    } on CoreProblem catch (e) {
      _error = e.kind == CoreTrouble.elsewhere
          ? "Your server doesn't allow signing in with another device. Sign "
                'in with your password there instead.'
          : "Couldn't make a code. Check your connection and try again.";
    } catch (e) {
      _error = "Couldn't make a code. Check your connection and try again.";
      Logs().w('Keepr: no sign-in code', e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final left = _until?.difference(DateTime.now());
    final over = left != null && left.isNegative;
    Widget step(int n, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$n',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(text, style: const TextStyle(fontSize: 15)),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton.filledTonal(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(KeeprIcons.arrow_back),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Sign in on another device',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                height: 1.05,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Scan this with the new device's camera in Keepr.",
              style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            Center(
              child: Container(
                width: 280,
                height: 280,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 30,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _code != null && !over
                      ? PrettyQrView.data(
                          key: ValueKey(_code),
                          data: _code.toString(),
                          decoration: const PrettyQrDecoration(
                            shape: PrettyQrSmoothSymbol(
                              roundFactor: 1,
                              color: Color(0xFF14161F),
                            ),
                          ),
                        )
                      : Center(
                          child: _loading
                              ? const CircularProgressIndicator()
                              : Icon(
                                  KeeprIcons.qr_code_2,
                                  size: 96,
                                  color: Colors.black12,
                                ),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14.5, color: cs.error),
              )
            else if (left != null)
              Center(
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: over ? cs.error : const Color(0xFF3FBF73),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        over
                            ? 'This code has run out'
                            : 'Works for ${left.inMinutes}:'
                                  '${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  step(1, 'On the new device, open Keepr and tap Scan QR code.'),
                  step(2, "Point it at this code. It's signed in."),
                  step(3, 'Confirm it from here, so it can read your messages.'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Only show this to yourself: anyone who scans it in time gets '
              'into your account. It works once.',
              style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: _loading ? null : _make,
              icon: const Icon(KeeprIcons.refresh),
              label: const Text('New code'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The camera, with a rounded frame and one line of help.
class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  final _key = GlobalKey(debugLabel: 'qr');
  StreamSubscription? _sub;
  bool _done = false;
  bool _light = false;
  QRViewController? _cam;

  @override
  void dispose() {
    _sub?.cancel();
    _cam?.dispose();
    super.dispose();
  }

  void _created(QRViewController c) {
    _cam = c;
    _sub = c.scannedDataStream.listen((scan) {
      final uri = Uri.tryParse(scan.code ?? '');
      if (_done || uri == null || uri.scheme != 'keepr' || uri.host != 'login') {
        return;
      }
      _done = true;
      c.pauseCamera();
      Navigator.of(context).pop(uri);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final cut = size.width * .76;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          QRView(
            key: _key,
            onQRViewCreated: _created,
            overlay: QrScannerOverlayShape(
              borderColor: Colors.white,
              borderRadius: 40,
              borderLength: cut / 2,
              borderWidth: 3,
              cutOutSize: cut,
              overlayColor: const Color(0x99000000),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(KeeprIcons.close),
                  ),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: 'Light',
                    onPressed: () async {
                      await _cam?.toggleFlash();
                      setState(() => _light = !_light);
                    },
                    icon: Icon(
                      _light ? KeeprIcons.flash_off : KeeprIcons.flash_on,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: size.height / 2 + cut / 2 + 28,
            child: const Column(
              children: [
                Text(
                  'Point at the code',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'On your other phone: your profile, then Sign in on another '
                  'device.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
