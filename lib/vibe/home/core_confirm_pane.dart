// SPDX-License-Identifier: AGPL-3.0-or-later

// Two devices make sure of each other: the same seven pictures on both.
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_confirm.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_security_ui.dart' show VibeButton, VibeHeroIcon;
import 'package:vibe/vibe/vibe_settings_style.dart';

class CoreConfirmPane extends StatefulWidget {
  final CoreAccount account;
  const CoreConfirmPane({required this.account, super.key});

  static bool _up = false;

  /// Asks [person] to compare pictures.
  static Future<void> ask(
    BuildContext context,
    CoreAccount account,
    String person,
  ) {
    if (_up) return Future.value();
    unawaited(
      account.confirm.askPerson(person).then((_) {}, onError: (_) {}),
    );
    return show(context, account);
  }

  /// Shows what's going on; with [ask] your other devices are asked first.
  static Future<void> show(
    BuildContext context,
    CoreAccount account, {
    bool ask = false,
  }) async {
    if (_up) return;
    _up = true;
    if (ask) unawaited(account.confirm.ask().then((_) {}, onError: (_) {}));
    try {
      await showVibeSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: VibeSettingsStyle.page(context),
        builder: (_) => CoreConfirmPane(account: account),
      );
    } finally {
      _up = false;
      // put away in the middle: called off for the other side too
      unawaited(account.confirm.stop());
    }
  }

  @override
  State<CoreConfirmPane> createState() => _CoreConfirmPaneState();
}

class _CoreConfirmPaneState extends State<CoreConfirmPane> {
  StreamSubscription<void>? _heard;
  CoreConfirm get _c => widget.account.confirm;

  @override
  void initState() {
    super.initState();
    _heard = _c.changes.listen((_) {
      if (!mounted) return;
      if (_c.step == CoreConfirmStep.done) VibeHaptics.medium();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _heard?.cancel();
    super.dispose();
  }

  void _run(Future<void> Function() work) =>
      unawaited(coreTry(context, work));

  void _shut() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final who = _c.own
        ? (_c.device ?? 'your other device')
        : formatDisplayHandle(_c.person!);
    final pictures = _c.pictures;
    var hero = KeeprIcons.shield;
    var wait = false;
    String title;
    String? words;
    Widget? body;
    final buttons = <Widget>[];
    switch (_c.step) {
      case CoreConfirmStep.asked:
        title = _c.own ? 'Is this you?' : 'Make sure it is them?';
        words = '$who wants to be confirmed.';
        buttons.addAll([
          VibeButton(label: 'Go on', onPressed: () => _run(_c.accept)),
          VibeButton(
            label: 'Not me',
            tonal: true,
            destructive: true,
            onPressed: _shut,
          ),
        ]);
      case CoreConfirmStep.none || CoreConfirmStep.waiting:
        title = 'Waiting for $who';
        words = _c.own
            ? 'Open Keepr there and tap Go on.'
            : 'Call them or meet: then you both see if the pictures match.';
        wait = true;
        buttons.add(VibeButton(label: 'Cancel', tonal: true, onPressed: _shut));
      case CoreConfirmStep.compare || CoreConfirmStep.checking:
        final said = _c.step == CoreConfirmStep.checking;
        title = said ? 'Waiting for $who' : 'The same on both?';
        wait = said;
        body = pictures.isEmpty
            ? Text(
                _c.numbers.join('  '),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              )
            : Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 14,
                children: [
                  for (final p in pictures)
                    SizedBox(
                      width: 78,
                      child: Column(
                        children: [
                          // the phone's own drawing: nothing is fetched, so
                          // nobody else learns which pictures these are
                          Text(p.picture, style: const TextStyle(fontSize: 34)),
                          const SizedBox(height: 4),
                          Text(
                            p.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
        if (!said) {
          buttons.addAll([
            VibeButton(label: 'They match', onPressed: () => _run(_c.same)),
            VibeButton(
              label: "They don't match",
              tonal: true,
              destructive: true,
              onPressed: () => _run(_c.different),
            ),
          ]);
        }
      case CoreConfirmStep.done:
        title = 'Confirmed';
        hero = KeeprIcons.verified_user;
        buttons.add(VibeButton(label: 'Done', onPressed: _shut));
      case CoreConfirmStep.failed:
        title = "It didn't work";
        words = 'It was called off, or took too long.';
        hero = KeeprIcons.gpp_maybe;
        buttons.addAll([
          if (_c.own)
            VibeButton(
              label: 'Try again',
              onPressed: () => _run(_c.ask),
            ),
          VibeButton(label: 'Close', tonal: true, onPressed: _shut),
        ]);
    }
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (body == null) ...[
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VibeHeroIcon(hero, size: 60),
                    if (wait)
                      const SizedBox.square(
                        dimension: 104,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            if (words != null) ...[
              const SizedBox(height: 8),
              Text(
                words,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  color: VibeSettingsStyle.text2(context),
                ),
              ),
            ],
            if (body != null) ...[const SizedBox(height: 20), body],
            const SizedBox(height: 22),
            for (final (i, b) in buttons.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              b,
            ],
          ],
        ),
      ),
    );
  }
}
