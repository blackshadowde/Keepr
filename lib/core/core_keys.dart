// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_problem.dart';

/// This device's keys. A new sign-in is a stranger until it's unlocked with
/// the recovery key: your other devices and the people you write with give it
/// no keys, so it can't read anything encrypted.
class CoreKeys
    implements rust.VerificationStateListener, rust.RecoveryStateListener {
  final rust.Encryption _keys;
  final _changes = StreamController<void>.broadcast();
  late final List<rust.TaskHandle> _handles;
  bool _closed = false;

  CoreKeys(rust.Client client) : _keys = client.encryption() {
    _handles = [
      _keys.verificationStateListener(listener: this),
      _keys.recoveryStateListener(listener: this),
    ];
  }

  Stream<void> get changes => _changes.stream;

  /// This device can't read encrypted messages, and the recovery key would
  /// change that.
  bool get locked =>
      !_closed &&
      _keys.verificationState() == rust.VerificationState.unverified &&
      switch (_keys.recoveryState()) {
        rust.RecoveryState.incomplete || rust.RecoveryState.enabled => true,
        _ => false,
      };

  /// Its owner has confirmed this device: people's apps give it keys.
  bool get confirmed =>
      !_closed && _keys.verificationState() == rust.VerificationState.verified;

  // one name for both listeners: the values aren't needed, only the news
  @override
  void onUpdate(Object status) {
    if (!_closed) _changes.add(null);
  }

  /// Takes the account's keys with the recovery key (or its passphrase).
  /// Older messages come from the backup after this.
  Future<void> unlock(String key) async {
    try {
      await _keys.recover(recoveryKey: key.trim());
    } on rust.SecretStorageRecoveryException catch (e) {
      final net = e.errorMessage.toLowerCase().contains('sending request');
      throw CoreProblem(
        net ? CoreTrouble.offline : CoreTrouble.wrongKey,
        // never the words themselves: they could hold part of the key
        'Opening the key store',
      );
    } on rust.ClientRecoveryException catch (e) {
      throw CoreProblem.from(e.source);
    } catch (e) {
      throw CoreProblem.from(e);
    }
    if (!_closed) _changes.add(null);
  }

  /// A new account's recovery key: turns the backup on and gives the key to
  /// write down.
  Future<String> create() async {
    try {
      return await _keys.enableRecovery(
        waitForBackupsToUpload: true,
        key: null,
        progressListener: _Quiet(),
      );
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  void close() {
    _closed = true;
    for (final h in _handles) {
      h.cancel();
    }
    _changes.close();
  }
}

class _Quiet implements rust.EnableRecoveryProgressListener {
  @override
  void onUpdate(Object status) {}
}
