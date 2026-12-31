// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/config/app_config.dart';

/// The text box in a question.
class DialogTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final String? labelText;
  final String? prefixText;
  final String? suffixText;
  final String? errorText;

  /// In place of the count of letters; '' shows none.
  final String? counterText;
  final bool obscureText;
  final bool readOnly;
  final bool autocorrect;
  final int? minLines;
  final int? maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextStyle? textStyle;
  const DialogTextField({
    this.controller,
    this.hintText,
    this.labelText,
    this.prefixText,
    this.suffixText,
    this.errorText,
    this.counterText,
    this.obscureText = false,
    this.readOnly = false,
    this.autocorrect = true,
    this.minLines,
    this.maxLines,
    this.maxLength,
    this.keyboardType,
    this.textStyle,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppConfig.borderRadius / 2),
      borderSide: BorderSide(color: theme.dividerColor),
    );
    return TextField(
      controller: controller,
      readOnly: readOnly,
      autocorrect: autocorrect,
      obscureText: obscureText,
      minLines: minLines,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType,
      style: textStyle,
      decoration: InputDecoration(
        border: line,
        enabledBorder: line,
        filled: true,
        fillColor: theme.colorScheme.surfaceBright,
        hintText: hintText,
        labelText: labelText,
        prefixText: prefixText,
        suffixText: suffixText,
        errorText: errorText,
        counterText: counterText,
      ),
    );
  }
}
