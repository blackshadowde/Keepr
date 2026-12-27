// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_problem.dart';

enum CoreConfirmStep {
  /// Nothing going on.
  none,

  /// Another device or person asks; [CoreConfirm.accept] or decline.
  asked,

  /// Waiting for the other side.
  waiting,

  /// Both show the same pictures, or not: [CoreConfirm.same] or different.
  compare,

  /// This side said they match; the other hasn't yet.
  checking,
  done,

  /// Called off, or the pictures didn't match.
  failed,
}

/// Two devices make sure of each other by showing the same seven pictures.
/// One at a time; follow [changes].
class CoreConfirm implements rust.SessionVerificationControllerDelegate {
  final Future<rust.SessionVerificationController> Function() _open;
  final String _me;

  /// Keeps the chat with someone fully up to date: comparing goes through it.
  /// With [make] it's made when there's none.
  final Future<void> Function(String person, {required bool make}) _near;
  final _changes = StreamController<void>.broadcast();
  rust.SessionVerificationController? _c;
  Future<rust.SessionVerificationController>? _opening;
  bool _closed = false;

  CoreConfirm(this._open, this._me, this._near);

  Stream<void> get changes => _changes.stream;

  CoreConfirmStep step = CoreConfirmStep.none;

  /// Who asked, and from which device; null when this side asked.
  String? person;
  String? device;
  bool get own => person == null || person == _me;

  List<({String picture, String name})> pictures = const [];

  /// For apps without pictures.
  List<int> numbers = const [];

  /// People compared with since the start. It can take the server half a
  /// minute to say so too.
  final fresh = <String>{};

  /// This side sent the request, so it also starts the comparison.
  bool _mine = false;

  bool get busy => switch (step) {
    CoreConfirmStep.none ||
    CoreConfirmStep.done ||
    CoreConfirmStep.failed => false,
    _ => true,
  };

  void _to(CoreConfirmStep s) {
    if (_closed) return;
    step = s;
    _changes.add(null);
  }

  /// Ready to be asked. Fails until the account's own keys are known here.
  Future<rust.SessionVerificationController> listen() =>
      _opening ??= _open().then(
        (c) {
          if (_closed) {
            c.dispose();
            throw const CoreProblem(CoreTrouble.other, 'Closed');
          }
          return _c = c..setDelegate(delegate: this);
        },
        onError: (Object e) {
          _opening = null;
          throw CoreProblem.from(e);
        },
      );

  Future<void> _do(
    Future<void> Function(rust.SessionVerificationController c) work,
  ) async {
    try {
      await work(await listen());
    } catch (e) {
      _to(CoreConfirmStep.failed);
      throw CoreProblem.from(e);
    }
  }

  void _fresh() {
    person = device = null;
    pictures = const [];
    numbers = const [];
  }

  /// Asks your other devices.
  Future<void> ask() async {
    if (busy) return;
    _fresh();
    _mine = true;
    _to(CoreConfirmStep.waiting);
    await _do((c) => c.requestDeviceVerification());
  }

  /// Asks a person.
  Future<void> askPerson(String id) async {
    if (busy) return;
    _fresh();
    person = id;
    _mine = true;
    _to(CoreConfirmStep.waiting);
    await _do((c) async {
      await _near(id, make: true);
      await c.requestUserVerification(userId: id);
    });
  }

  Future<void> accept() async {
    if (step != CoreConfirmStep.asked) return;
    _to(CoreConfirmStep.waiting);
    await _do((c) => c.acceptVerificationRequest());
  }

  Future<void> same() async {
    if (step != CoreConfirmStep.compare) return;
    _to(CoreConfirmStep.checking);
    await _do((c) => c.approveVerification());
  }

  Future<void> different() async {
    if (step != CoreConfirmStep.compare) return;
    await _do((c) => c.declineVerification());
    _to(CoreConfirmStep.failed);
  }

  /// Calls it off, at any point.
  Future<void> stop() async {
    if (!busy) return _to(CoreConfirmStep.none);
    _to(CoreConfirmStep.none);
    try {
      await _c?.cancelVerification();
    } catch (_) {
      // it ends by itself after a while
    }
  }

  @override
  void didReceiveVerificationRequest(
    rust.SessionVerificationRequestDetails details,
  ) {
    // one at a time: the first goes on
    if (_closed || busy) return;
    unawaited(_asked(details));
  }

  Future<void> _asked(rust.SessionVerificationRequestDetails d) async {
    try {
      await _c?.acknowledgeVerificationRequest(
        senderId: d.senderProfile.userId,
        flowId: d.flowId,
      );
    } catch (_) {
      // gone already
      return;
    }
    if (busy) return;
    _fresh();
    _mine = false;
    person = d.senderProfile.userId;
    device = d.deviceDisplayName ?? d.deviceId;
    if (!own) {
      unawaited(
        _near(person!, make: false).then((_) {}, onError: (_) {}),
      );
    }
    _to(CoreConfirmStep.asked);
  }

  @override
  void didAcceptVerificationRequest() {
    if (!_mine || step != CoreConfirmStep.waiting) return;
    // both are there: the side that asked starts
    unawaited(
      _do((c) => c.startSasVerification()).then((_) {}, onError: (_) {}),
    );
  }

  @override
  void didStartSasVerification() {}

  @override
  void didReceiveVerificationData(rust.SessionVerificationData data) {
    if (_closed || step == CoreConfirmStep.none) return;
    switch (data) {
      case rust.EmojisSessionVerificationData(:final emojis):
        pictures = [
          for (final e in emojis) (picture: e.symbol(), name: e.description()),
        ];
        for (final e in emojis) {
          e.dispose();
        }
      case rust.DecimalsSessionVerificationData(:final values):
        numbers = values;
    }
    _to(CoreConfirmStep.compare);
  }

  @override
  void didFail() => _ended();

  @override
  void didCancel() => _ended();

  void _ended() {
    if (step != CoreConfirmStep.none) _to(CoreConfirmStep.failed);
  }

  @override
  void didFinish() {
    if (step == CoreConfirmStep.none) return;
    if (!own) fresh.add(person!);
    _to(CoreConfirmStep.done);
  }

  void close() {
    _closed = true;
    _c?.setDelegate(delegate: null);
    _c?.dispose();
    _c = null;
    _changes.close();
  }
}
