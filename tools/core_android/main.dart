// SPDX-License-Identifier: AGPL-3.0-or-later

// Run on an emulator by the "Rust core on Android" workflow, as a release
// build: can lib/core/ reach real servers from a phone? Signs in nowhere.
import 'package:flutter/widgets.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_library.dart';
import 'package:vibe/core/core_phone.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  CoreLibrary.logs = true;
  // these have a bad certificate each and must be refused; run.sh reads the
  // reason in the log
  const bad = String.fromEnvironment('BAD');
  for (final s in bad.split(',')) {
    try {
      await CoreAccount.reach(await CorePhone.place(), s);
    } catch (_) {}
  }
  const servers = String.fromEnvironment('SERVERS');
  for (final s in servers.split(',')) {
    try {
      await CoreAccount.reach(await CorePhone.place(), s);
      debugPrint('REACH OK $s');
    } catch (e) {
      debugPrint('REACH FAILED $s: $e');
    }
  }
  debugPrint('REACH DONE');
}
