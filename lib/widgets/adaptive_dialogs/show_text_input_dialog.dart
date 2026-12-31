// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/adaptive_dialog_action.dart';
import 'package:vibe/widgets/adaptive_dialogs/dialog_text_field.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart'
    show DialogWords;

/// Asks for a few words. Null when it was closed without them. [validator]
/// says what's wrong with them, or null when they're fine.
Future<String?> showTextInputDialog({
  required BuildContext context,
  required String title,
  String? message,
  String? okLabel,
  String? cancelLabel,
  String? hintText,
  String? labelText,
  String? initialText,
  String? prefixText,
  String? suffixText,
  String? Function(String input)? validator,
  TextInputType? keyboardType,
  int? minLines,
  int? maxLines,
  int? maxLength,
  bool obscureText = false,
  bool autocorrect = true,
  bool isDestructive = false,
  bool useRootNavigator = true,
}) {
  var input = initialText ?? '';
  final wrong = ValueNotifier<String?>(null);
  return showVibeDialog<String>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (context) {
      final words = L10n.of(context);
      void done() {
        wrong.value = validator?.call(input);
        if (wrong.value == null) Navigator.of(context).pop(input);
      }

      return AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null) DialogWords(message),
            const SizedBox(height: 16),
            _Box(
              text: input,
              onChanged: (now) => input = now,
              builder: (text) => ValueListenableBuilder(
                valueListenable: wrong,
                builder: (_, error, _) => DialogTextField(
                  controller: text,
                  errorText: error,
                  hintText: hintText,
                  labelText: labelText,
                  prefixText: prefixText,
                  suffixText: suffixText,
                  minLines: minLines,
                  // hidden words are always one line
                  maxLines: obscureText ? 1 : maxLines,
                  maxLength: maxLength,
                  keyboardType: keyboardType,
                  obscureText: obscureText,
                  autocorrect: autocorrect,
                ),
              ),
            ),
          ],
        ),
        actions: [
          AdaptiveDialogAction(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(cancelLabel ?? words.cancel),
          ),
          AdaptiveDialogAction(
            autofocus: true,
            onPressed: done,
            child: Text(
              okLabel ?? words.ok,
              style: isDestructive
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
          ),
        ],
      );
    },
  );
}

/// Holds what's typed for as long as the question is there.
class _Box extends StatefulWidget {
  final String text;
  final ValueChanged<String> onChanged;
  final Widget Function(TextEditingController text) builder;
  const _Box({
    required this.text,
    required this.onChanged,
    required this.builder,
  });

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  late final _text = TextEditingController(text: widget.text)
    ..addListener(_typed);

  void _typed() => widget.onChanged(_text.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_text);
}
