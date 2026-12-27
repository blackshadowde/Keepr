// SPDX-License-Identifier: AGPL-3.0-or-later

// Save all: one at a time, says how far it is, and only tries again what
// didn't work.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_notice.dart';
import 'package:vibe/vibe/vibe_save_all.dart';

void main() {
  testWidgets('saves them all, and the missed one after that', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.fluttercandies/photo_manager'),
          (_) async => 3,
        );
    var busy = 0, most = 0, broken = true;
    final did = <String>[];
    VibeSaveJob job(String id) => (
      id: id,
      save: () async {
        busy++;
        if (busy > most) most = busy;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        busy--;
        if (id == 'b' && broken) throw 'no connection';
        did.add(id);
      },
      look: () => const ColoredBox(color: Colors.teal),
    );
    final jobs = [job('a'), job('b'), job('c')];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => VibeNoticeHost(child: child!),
        home: Scaffold(
          body: Center(
            child: VibeSaveAllButton(jobs: jobs, ink: Colors.black),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save all'));
    await tester.pump(const Duration(milliseconds: 20));
    // on the button, and in the notice
    expect(find.text('0 of 3'), findsOneWidget);
    expect(find.text('Saving 1 of 3'), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(did, ['a', 'c']);
    expect(most, 1);
    expect(find.text('Save the rest'), findsOneWidget);
    expect(find.text('2 saved, 1 not'), findsOneWidget);
    broken = false;
    await tester.tap(find.text('Save the rest'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(did, ['a', 'c', 'b']);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('3 photos saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });
}
