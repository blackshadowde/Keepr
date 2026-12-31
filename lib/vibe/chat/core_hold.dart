// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_phone.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/home/core_storage.dart';
import 'package:vibe/vibe/vibe_connections.dart';
import 'package:vibe/vibe/vibe_direct.dart';
import 'package:vibe/vibe/vibe_ntfy.dart';
import 'package:vibe/vibe/vibe_status.dart' show VibeStatus;

/// Holds the account on the new engine, so it's open once however many ask.
/// With Direct connection (or Built-in) on, it stays open when its screens
/// are closed and is opened with Keepr, so messages go on notifying. Nothing
/// happens for someone who never signed in there.
class CoreHold {
  static final it = CoreHold();

  final Future<CorePlace> Function() place;
  final Future<bool> Function(CorePlace) any;
  final Future<CoreAccount?> Function(CorePlace) reopen;

  /// Does Android let Keepr run on when it's left?
  final bool Function() stays;
  CoreHold({
    this.place = CorePhone.place,
    this.any = CoreAccount.any,
    this.reopen = CoreAccount.reopen,
    this.stays = _direct,
  });

  static bool _direct() =>
      Platform.isAndroid && (VibeDirect.enabled || VibeNtfy.enabled);

  CoreAccount? _account;
  CoreAccount? get account => _account;
  Future<CoreAccount?>? _opening;
  CoreUpkeep? _upkeep;
  CoreNotices? _notices;
  AppLifecycleListener? _life;

  /// The new engine's screens are open.
  bool _page = false;

  /// For its screens: the account, opened if it isn't. Null when nobody is
  /// signed in.
  Future<CoreAccount?> enter() {
    _page = true;
    return _open();
  }

  /// Someone just signed in on its screens.
  void take(CoreAccount account) {
    _page = true;
    _keep(account);
  }

  /// Its screens were closed.
  Future<void> leave() async {
    _page = false;
    await _opening?.then((_) {}, onError: (_) {});
    await _settle();
  }

  /// Keepr started, with or without a screen.
  Future<void> wake() async {
    if (_account != null || !stays()) return;
    try {
      if (!await any(await place())) return;
      await _open();
      await _settle();
    } catch (_) {
      // opening its screens says what's wrong
    }
  }

  /// Closed and opened again, to begin anew with other rules.
  Future<CoreAccount?> again() async {
    await _close();
    return _open();
  }

  Future<void> signOut() async {
    final account = _account;
    if (account == null) return;
    _account = null;
    await _notices?.clear();
    _drop(account);
    await account.signOut();
  }

  Future<CoreAccount?> _open() {
    final have = _account;
    if (have != null) return Future.value(have);
    return _opening ??= () async {
      try {
        final got = await reopen(await place());
        if (got != null) _keep(got);
        return got;
      } finally {
        _opening = null;
      }
    }();
  }

  /// Nobody needs it any more.
  Future<void> _settle() async {
    if (!_page && !stays()) await _close();
  }

  Future<void> _close() async {
    final account = _account;
    if (account == null) return;
    _account = null;
    _drop(account);
    await account.close();
  }

  void _drop(CoreAccount account) {
    _life?.dispose();
    _life = null;
    _upkeep?.close();
    _notices?.close();
    _upkeep = null;
    _notices = null;
    VibeConnections.leave(account.id);
  }

  void _keep(CoreAccount account) {
    if (identical(account, _account)) return;
    _account = account
      ..openly = AppSettings.sendPublicReadReceipts.value
      ..strictly = AppSettings.vibeStrictNew.value;
    // who may see your status, as set in Security
    account.statuses.mayShow = (p) =>
        switch (AppSettings.vibeStatusAudience.value) {
          'nobody' => false,
          'picked' => AppSettings.vibeStatusAllowed.value
              .split(',')
              .contains(p),
          _ => true,
        };
    unawaited(CoreStorage.apply(account));
    _upkeep = CoreUpkeep(account);
    _notices = CoreNotices(account);
    // the song you're playing goes out with this account too
    VibeConnections.join(account.id, (
      mine: () {
        final s = account.statuses.mine;
        return s == null ? null : VibeStatus.fromContent(s.raw);
      },
      publish: (s) => account.statuses.put(s.toContent()),
    ));
    _life = AppLifecycleListener(onHide: _hidden, onShow: account.resume);
    if (!CoreNotices.front) account.stay();
  }

  void _hidden() {
    if (stays()) {
      _account?.stay();
    } else if (_page) {
      unawaited(_account?.pause());
    } else {
      unawaited(_close());
    }
  }
}
