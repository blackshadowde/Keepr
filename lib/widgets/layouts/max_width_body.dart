// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/config/themes.dart';

/// A page's content at a comfortable width: edge to edge on a phone, a card
/// in the middle of a wide screen.
class MaxWidthBody extends StatelessWidget {
  static const _width = VibeThemes.columnWidth * 1.5;

  final Widget child;
  final bool withScrolling;
  final EdgeInsets? innerPadding;
  const MaxWidthBody({
    required this.child,
    this.withScrolling = true,
    this.innerPadding,
    super.key,
  });

  Widget _card(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: SizedBox(
        width: _width,
        child: Material(
          clipBehavior: Clip.hardEdge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConfig.borderRadius),
            side: BorderSide(color: Theme.of(context).dividerColor),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: child,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, box) {
        final body = box.maxWidth > _width ? _card(context) : child;
        return withScrolling
            ? SingleChildScrollView(padding: innerPadding, child: body)
            : body;
      },
    ),
  );
}
