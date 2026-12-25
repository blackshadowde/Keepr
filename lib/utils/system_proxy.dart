// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Uses the proxy set for the phone's network (Wi-Fi settings, or a managed
/// network). Without it Keepr can't connect at all on networks that need
/// one, while other apps there work.
class SystemProxy extends HttpOverrides {
  static String _proxy = 'DIRECT';
  static AppLifecycleListener? _life;

  static Future<void> start() async {
    if (kIsWeb || !Platform.isAndroid) return;
    HttpOverrides.global = SystemProxy();
    await refresh();
    // another network may need another one
    _life ??= AppLifecycleListener(onResume: refresh);
  }

  /// Asks Android which proxy the network in use has.
  static Future<void> refresh() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final p = await const MethodChannel('vibe/system')
          .invokeMethod<String>('systemProxy')
          .timeout(const Duration(seconds: 2));
      // through the proxy; if that one doesn't answer, straight on
      _proxy = p == null || p.isEmpty ? 'DIRECT' : 'PROXY $p; DIRECT';
    } catch (_) {
      // a notification handled without the app: as before
    }
  }

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) {
    final host = url.host;
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1') {
      return 'DIRECT';
    }
    return _proxy;
  }
}
