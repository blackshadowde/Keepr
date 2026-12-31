// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/url_launcher.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/adaptive_dialog_action.dart';

enum OkCancelResult { ok, cancel }

/// A question with two answers. Null when it was closed without one.
Future<OkCancelResult?> showOkCancelAlertDialog({
  required BuildContext context,
  required String title,
  String? message,
  String? okLabel,
  String? cancelLabel,

  /// It removes or ends something: a red sign, and a red answer.
  bool isDestructive = false,
  bool useRootNavigator = true,
}) => showVibeDialog<OkCancelResult>(
  context: context,
  useRootNavigator: useRootNavigator,
  builder: (context) {
    final words = L10n.of(context);
    void say(OkCancelResult r) => Navigator.of(context).pop(r);
    final yes = AdaptiveDialogAction(
      key: const Key('ok_cancel_alert_dialog_ok_button'),
      autofocus: true,
      onPressed: () => say(OkCancelResult.ok),
      child: Text(okLabel ?? words.ok),
    );
    return AlertDialog(
      icon: isDestructive ? const _RedSign() : null,
      title: Text(title),
      content: message == null ? null : DialogWords(message),
      actions: [
        AdaptiveDialogAction(
          key: const Key('ok_cancel_alert_dialog_cancel_button'),
          onPressed: () => say(OkCancelResult.cancel),
          child: Text(cancelLabel ?? words.cancel),
        ),
        if (isDestructive)
          TextButtonTheme(
            data: TextButtonThemeData(
              style: vibeDangerAnswer(Theme.of(context).colorScheme),
            ),
            child: yes,
          )
        else
          yes,
      ],
    );
  },
);

/// Says something, with one button to close it.
Future<OkCancelResult?> showOkAlertDialog({
  required BuildContext context,
  required String title,
  String? message,
  String? okLabel,
  bool useRootNavigator = true,
}) => showVibeDialog<OkCancelResult>(
  context: context,
  useRootNavigator: useRootNavigator,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: message == null ? null : DialogWords(message),
    actions: [
      AdaptiveDialogAction(
        autofocus: true,
        onPressed: () => Navigator.of(context).pop(OkCancelResult.ok),
        child: Text(okLabel ?? L10n.of(context).close),
      ),
    ],
  ),
);

/// What a question says: it can be selected, and its links open.
class DialogWords extends StatelessWidget {
  final String words;
  const DialogWords(this.words, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SelectableLinkify(
      text: words,
      textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
      style: TextStyle(color: cs.onSurface),
      linkStyle: TextStyle(color: cs.primary, decorationColor: cs.primary),
      options: const LinkifyOptions(humanize: false),
      onOpen: (link) => UrlLauncher(context, link.url).launchUrl(),
    );
  }
}

class _RedSign extends StatelessWidget {
  const _RedSign();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Icon(
        KeeprIcons.warning_amber,
        size: 26,
        color: cs.onErrorContainer,
      ),
    );
  }
}
