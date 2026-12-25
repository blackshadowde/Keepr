// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'core_account.dart';

class _PhoneVault implements CoreVault {
  static const _storage = FlutterSecureStorage();
  const _PhoneVault();

  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// The phone's side of [CorePlace]: secure storage, a folder, the network's
/// proxy, and Android's own certificate check.
abstract class CorePhone {
  static const _channel = MethodChannel('vibe/system');

  /// Android phones only for now.
  static bool get able => Platform.isAndroid;

  static Future<CorePlace> place() async {
    final support = await getApplicationSupportDirectory();
    String? proxy;
    try {
      proxy = await _channel
          .invokeMethod<String>('systemProxy')
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // no answer: straight on
    }
    return CorePlace(
      folder: '${support.path}/core',
      vault: const _PhoneVault(),
      proxy: proxy == null || proxy.isEmpty ? null : 'http://$proxy',
      prepare: () => _channel.invokeMethod<bool>('coreStart'),
    );
  }
}
