// SPDX-License-Identifier: AGPL-3.0-or-later

// The questions, the box for a few words, the list to pick from and the
// waiting pane every screen uses; and days and times in words.
import 'dart:async';

import 'package:async/async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_modal_action_popup.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_text_input_dialog.dart';
import 'package:vibe/widgets/future_loading_dialog.dart';

Widget _app(void Function(BuildContext) here) => MaterialApp(
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  home: Scaffold(
    body: Builder(
      builder: (c) {
        here(c);
        return const SizedBox.expand();
      },
    ),
  ),
);

void main() {
  late BuildContext context;
  Future<void> page(WidgetTester tester) async {
    await tester.pumpWidget(_app((c) => context = c));
    // the words of the language come a moment later
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a question', (tester) async {
    await page(tester);
    OkCancelResult? said;
    void ask({bool red = false}) => unawaited(
      showOkCancelAlertDialog(
        context: context,
        title: 'Leave the group?',
        message: 'You can come back.',
        okLabel: 'Leave',
        isDestructive: red,
      ).then((r) => said = r),
    );
    ask(red: true);
    await settle(tester);
    expect(find.byIcon(KeeprIcons.warning_amber), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await settle(tester);
    expect(said, OkCancelResult.ok);
    ask();
    await settle(tester);
    expect(find.byIcon(KeeprIcons.warning_amber), findsNothing);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(said, OkCancelResult.cancel);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a few words, checked', (tester) async {
    await page(tester);
    String? got;
    unawaited(
      showTextInputDialog(
        context: context,
        title: 'Name',
        initialText: 'Sun',
        validator: (s) => s.length < 5 ? 'Too short' : null,
      ).then((r) => got = r),
    );
    await settle(tester);
    expect(find.text('Sun'), findsOneWidget);
    await tester.tap(find.text('Ok'));
    await settle(tester);
    expect(find.text('Too short'), findsOneWidget);
    expect(got, isNull);
    await tester.enterText(find.byType(TextField), 'Sunday');
    await tester.tap(find.text('Ok'));
    await settle(tester);
    expect(got, 'Sunday');
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('picking one', (tester) async {
    await page(tester);
    int? got;
    unawaited(
      showModalActionPopup<int>(
        context: context,
        title: 'What now?',
        actions: const [
          AdaptiveModalAction(label: 'One', value: 1),
          AdaptiveModalAction(label: 'Two', value: 2, isDestructive: true),
        ],
      ).then((r) => got = r),
    );
    await settle(tester);
    await tester.tap(find.text('Two'));
    await settle(tester);
    expect(got, 2);
  });

  testWidgets('waiting: quick, slow, and wrong', (tester) async {
    await page(tester);
    Result<int>? got;
    void start(Future<int> Function() work) {
      got = null;
      unawaited(
        showFutureLoadingDialog(
          context: context,
          future: work,
        ).then((r) => got = r),
      );
    }

    final spin = find.byType(CircularProgressIndicator);
    start(() async => 7);
    await tester.pump();
    await tester.pump();
    expect(got?.result, 7);
    expect(spin, findsNothing);

    final slow = Completer<int>();
    start(() => slow.future);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(spin, findsOneWidget);
    slow.complete(8);
    await settle(tester);
    expect(got?.result, 8);
    expect(spin, findsNothing);

    start(() async => throw const FormatException('no'));
    await settle(tester);
    expect(find.byIcon(KeeprIcons.error_outline), findsOneWidget);
    await tester.tap(find.text('Close'));
    await settle(tester);
    expect(got?.error, isFormatException);
    expect(got?.result, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('days and times', (tester) async {
    await page(tester);
    final now = DateTime.now();
    final noon = DateTime(now.year, now.month, now.day, 12, 5);
    expect(noon.localizedTimeShort(context), '12:05 PM');
    expect(noon.localizedDate(context), 'Today');
    final before = DateTime(now.year, now.month, now.day - 1, 12);
    expect(before.localizedDate(context), 'Yesterday');
    // the weekday, also over the turn of the year
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    expect(before.localizedTimeShort(context), days[before.weekday - 1]);
    final old = DateTime(2019, 3, 4, 9, 7, 30);
    expect(old.localizedTimeShort(context), 'Mar 4, 2019');
    expect(old.localizedDate(context), 'March 4, 2019');
    expect(old.localizedDetailedTime(context), contains('9:07:30'));
    final later = old.add(const Duration(minutes: 4));
    expect(old.sameEnvironment(later), isTrue);
    expect(old.sameEnvironment(old.add(const Duration(minutes: 5))), isFalse);
    expect(old < later && later > old && old <= old && old >= old, isTrue);
  });
}
