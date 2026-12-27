// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_problem.dart';

enum CoreRecovery {
  unknown,

  /// There's no recovery key yet: one can be made here.
  none,

  /// This device waits for the recovery key.
  locked,

  /// There's none, and this device isn't confirmed either: only starting
  /// over, or another device, helps.
  lost,
  ready,
}

/// This device's keys. A new sign-in is a stranger until it's unlocked with
/// the recovery key: your other devices and the people you write with give it
/// no keys, so it can't read anything encrypted.
class CoreKeys
    implements rust.VerificationStateListener, rust.RecoveryStateListener {
  final rust.Encryption _keys;
  final _changes = StreamController<void>.broadcast();
  late final List<rust.TaskHandle> _handles;
  bool _closed = false;

  final String _me;

  CoreKeys(rust.Client client)
    : _keys = client.encryption(),
      _me = client.userId() {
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

  /// How far this device is with the recovery key.
  CoreRecovery get recovery {
    if (_closed) return CoreRecovery.unknown;
    if (locked) return CoreRecovery.locked;
    return switch (_keys.recoveryState()) {
      rust.RecoveryState.enabled => CoreRecovery.ready,
      rust.RecoveryState.incomplete => CoreRecovery.locked,
      rust.RecoveryState.disabled =>
        confirmed ? CoreRecovery.none : CoreRecovery.lost,
      rust.RecoveryState.unknown => CoreRecovery.unknown,
    };
  }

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

  /// A new recovery key; the old one stops working. Older messages stay
  /// readable with the new one.
  Future<String> change() async {
    try {
      return await _keys.resetRecoveryKey();
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  rust.IdentityResetHandle? _over;

  /// New keys for the whole account and a new recovery key, when the old one
  /// is lost: older messages that aren't on a device stay locked, and people
  /// see that the keys changed. The server may want the [password]
  /// ([CoreTrouble.needsPassword]); nothing has changed before it was right.
  /// Some want it approved on their own page: [open] shows it, and this waits
  /// up to two minutes for it.
  Future<String> startOver({
    String? password,
    Future<void> Function(Uri page)? open,
  }) async {
    try {
      final asks = _over ??= await _keys.resetIdentity();
      if (asks != null) {
        switch (asks.authType()) {
          case rust.UiaaCrossSigningResetAuthType(:final info):
            if (password == null) {
              throw const CoreProblem(CoreTrouble.needsPassword, '');
            }
            await asks.reset(
              auth: rust.PasswordAuthData(
                rust.AuthDataPasswordDetails(
                  identifier: _me,
                  password: password,
                  session: info.session,
                ),
              ),
            );
          case rust.OAuthCrossSigningResetAuthType(:final info):
            final page = Uri.parse(info.approvalUrl);
            if (open == null || !page.isScheme('https')) {
              throw const CoreProblem(CoreTrouble.elsewhere, '');
            }
            await open(page);
            await asks.reset(auth: rust.OAuthAuthData(info.session));
        }
        asks.dispose();
        _over = null;
      }
    } catch (e) {
      var p = CoreProblem.from(e);
      // asked for the password once more: it was the wrong one
      if (password != null && p.detail.contains('User-Interactive')) {
        p = CoreProblem(CoreTrouble.wrongPassword, p.detail);
      }
      // asked afresh next time
      if (p.kind != CoreTrouble.needsPassword) _over = null;
      throw p;
    }
    return create();
  }

  /// Writes the keys of every message this device can read to [path], locked
  /// with [password]. Other apps can read the file too.
  Future<void> save(String path, String password) async {
    try {
      await _keys.exportRoomKeys(path: path, passphrase: password);
    } catch (e) {
      throw CoreProblem.from(e);
    }
  }

  /// Reads such a file. Gives how many keys were new here.
  Future<int> read(String path, String password) async {
    try {
      final got = await _keys.importRoomKeys(path: path, passphrase: password);
      return got.importedCount;
    } catch (e) {
      throw CoreProblem(CoreTrouble.badFile, '$e');
    }
  }

  void close() {
    _closed = true;
    _over = null;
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
