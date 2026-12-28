// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_confirm.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/core/core_phone.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/utils/client_manager.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/home/core_confirm_pane.dart';
import 'package:vibe/vibe/home/core_first.dart';
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_recovery.dart';
import 'package:vibe/vibe/vibe_connections.dart';
import 'package:vibe/vibe/vibe_direct.dart';
import 'package:vibe/vibe/vibe_ntfy.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_status.dart' show VibeStatus;

/// The new engine to try: sign in, then the real screens as they move
/// over one by one (docs/keepr-rust.md).
class VibeCoreTrialPage extends StatefulWidget {
  const VibeCoreTrialPage({super.key});

  static void open(BuildContext context) => Navigator.of(
    context,
    // over both columns of today's settings on a tablet
    rootNavigator: true,
  ).push(
    MaterialPageRoute<void>(builder: (_) => const VibeCoreTrialPage()),
  );

  @override
  State<VibeCoreTrialPage> createState() => _VibeCoreTrialPageState();
}

int _memory() => ProcessInfo.currentRss ~/ (1024 * 1024);

class _VibeCoreTrialPageState extends State<VibeCoreTrialPage> {
  CoreDoors? _doors;
  late final AppLifecycleListener _life;

  final _panes = GlobalKey<CorePanesState>();
  CoreAccount? _account;
  StreamSubscription<CoreSync>? _syncs;
  StreamSubscription<void>? _keys;
  StreamSubscription<void>? _asks;
  bool _turning = false;
  CoreUpkeep? _upkeep;
  CoreNotices? _notices;
  String _voice = '';
  var _clock = Stopwatch();
  bool _busy = true;
  Object? _problem;

  // the numbers to compare
  final _steps = <CoreStep, int>{};
  int? _opened;
  int? _shown;
  int? _onlineAfter;
  int? _added;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: _hide,
      onShow: () => _account?.resume(),
    );
    unawaited(_run((place) => CoreAccount.reopen(place)));
  }

  /// Like today's Direct connection: with it on, Android lets Keepr run on
  /// and messages keep coming in to notify.
  void _hide() {
    final direct = VibeDirect.enabled || VibeNtfy.enabled;
    direct && Platform.isAndroid ? _account?.stay() : _account?.pause();
  }

  @override
  void dispose() {
    _life.dispose();
    _syncs?.cancel();
    _keys?.cancel();
    _asks?.cancel();
    _upkeep?.close();
    _notices?.close();
    VibeConnections.leave(_voice);
    unawaited(_account?.close());
    super.dispose();
  }

  Future<void> _run(Future<CoreAccount?> Function(CorePlace) work) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final before = _memory();
    final clock = _clock = Stopwatch()..start();
    _steps.clear();
    try {
      final place = await CorePhone.place();
      _doors = CoreDoors(place);
      final account = await work(place);
      if (account == null) return;
      if (!mounted) return await account.close();
      _opened = clock.elapsedMilliseconds;
      _account = account
        ..openly = AppSettings.sendPublicReadReceipts.value
        ..strictly = AppSettings.vibeStrictNew.value;
      _upkeep = CoreUpkeep(account);
      _notices = CoreNotices(account);
      void onSync(CoreSync s) {
        if (s == CoreSync.online) _onlineAfter ??= clock.elapsedMilliseconds;
        if (mounted) setState(() {});
      }

      _syncs = account.syncs.listen(onSync);
      onSync(account.sync);
      unawaited(_hear(account));
      // who may see your status, as set in Security
      account.statuses.mayShow = (p) =>
          switch (AppSettings.vibeStatusAudience.value) {
            'nobody' => false,
            'picked' => AppSettings.vibeStatusAllowed.value
                .split(',')
                .contains(p),
            _ => true,
          };
      // the song you're playing goes out with this account too
      VibeConnections.join(_voice = account.id, (
        mine: () {
          final s = account.statuses.mine;
          return s == null ? null : VibeStatus.fromContent(s.raw);
        },
        publish: (s) => account.statuses.put(s.toContent()),
      ));
      if (!account.strict) {
        _keys = account.keys.changes.listen((_) => unawaited(_turnStrict()));
        unawaited(_turnStrict());
      }
      unawaited(
        account.chats.ready.then((_) {
          _shown = clock.elapsedMilliseconds;
          _added = _memory() - before;
          if (mounted) setState(() {});
        }),
      );
    } catch (e) {
      _problem = e;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Another device asks to be confirmed: its question comes up by itself.
  Future<void> _hear(CoreAccount account) async {
    await _asks?.cancel();
    if (!mounted || !identical(account, _account)) return;
    _asks = account.confirm.changes.listen((_) {
      if (mounted && account.confirm.step == CoreConfirmStep.asked) {
        unawaited(CoreConfirmPane.show(context, account));
      }
    });
    // only possible once the account's own keys have come
    for (var i = 0; i < 60; i++) {
      if (!mounted || !identical(account, _account)) return;
      try {
        await account.confirm.listen();
        return;
      } catch (_) {
        await Future<void>.delayed(Duration(seconds: i < 10 ? 2 : 20));
      }
    }
  }

  /// Just unlocked: opened again, so that from now on its messages can only be
  /// read on devices their owners have confirmed. Waits for a quiet moment.
  Future<void> _turnStrict() async {
    final account = _account;
    if (_turning || account == null || !account.turnsStrict) return;
    _turning = true;
    await _keys?.cancel();
    do {
      await Future<void>.delayed(const Duration(seconds: 3));
      if (!mounted || !identical(account, _account)) return;
      // not under an open chat or pane
    } while (!(ModalRoute.of(context)?.isCurrent ?? true) ||
        (_panes.currentState?.busy ?? false));
    await _syncs?.cancel();
    setState(() {
      _account = null;
      _busy = true;
    });
    _upkeep?.close();
    _notices?.close();
    VibeConnections.leave(_voice);
    await account.close();
    if (mounted) await _run((place) => CoreAccount.reopen(place));
    _turning = false;
  }

  /// Someone came in through the first page.
  void _in(CoreAccount account, {required bool fresh}) {
    unawaited(
      _run((_) async => account).then((_) async {
        if (!fresh) return;
        // a new account: the way back to its messages, while it's fresh
        for (var i = 0; i < 40; i++) {
          if (!mounted || !identical(account, _account)) return;
          if (account.keys.recovery == CoreRecovery.none) {
            return CoreRecoveryPane.show(context, account);
          }
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }),
    );
  }

  Future<void> _signOut() async {
    final account = _account;
    if (account == null) return;
    _upkeep?.close();
    _notices?.close();
    VibeConnections.leave(_voice);
    await _syncs?.cancel();
    setState(() {
      _account = null;
      _busy = true;
      _opened = _shown = _onlineAfter = _added = null;
    });
    try {
      await account.signOut();
    } catch (e) {
      _problem = e;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    if (account != null) {
      return CorePanes(
        key: _panes,
        account: account,
        home: VibeCoreHome(
        account: account,
        numbers: _Numbers(
          today: ClientManager.startTime,
          steps: _steps,
          opened: _opened,
          shown: _shown,
          online: _onlineAfter,
          added: _added,
        ),
        onSignOut: _signOut,
        ),
      );
    }
    final doors = _doors;
    if (_busy || (doors == null && _problem == null)) {
      return Scaffold(
        backgroundColor: VibeSettingsStyle.page(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_problem case final problem?) {
      return VibeTitledPage(
        title: 'New engine',
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText(
              '${coreSay(problem)}\n\n${CoreProblem.from(problem).detail}',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FilledButton(
              onPressed: () =>
                  unawaited(_run((place) => CoreAccount.reopen(place))),
              child: const Text('Try again'),
            ),
          ),
        ],
      );
    }
    return CoreFirstPage(
      doors: doors!,
      onIn: _in,
      note:
          'Try the new engine with a test account. It keeps its own data and '
          "doesn't touch the account you use now.",
    );
  }
}

class _Numbers extends StatelessWidget {
  final int? today;

  /// Only while signing in for the first time.
  final Map<CoreStep, int> steps;
  final int? opened;
  final int? shown;
  final int? online;
  final int? added;
  const _Numbers({
    required this.today,
    required this.steps,
    required this.opened,
    required this.shown,
    required this.online,
    required this.added,
  });

  @override
  Widget build(BuildContext context) {
    String ms(int? v) => v == null ? '…' : '$v ms';
    return VibeCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        for (final (icon, name, value) in [
          (Icons.history_rounded, "Today's engine, ready", ms(today)),
          if (steps.isEmpty)
            (Icons.bolt_rounded, 'New engine, ready', ms(opened))
          else ...[
            (
              Icons.travel_explore_rounded,
              'Server found',
              ms(steps[CoreStep.serverFound]),
            ),
            (Icons.key_rounded, 'Signed in', ms(steps[CoreStep.signedIn])),
            (Icons.bolt_rounded, 'Set up for the first time', ms(opened)),
          ],
          (Icons.forum_rounded, 'Chats shown', ms(shown)),
          (Icons.wifi_rounded, 'Connected', ms(online)),
          (
            Icons.memory_rounded,
            'Memory added',
            added == null ? '…' : '$added MB',
          ),
        ])
          VibeSettingsRow(
            icon: icon,
            title: name,
            value: value,
            chevron: false,
          ),
      ],
    );
  }
}
