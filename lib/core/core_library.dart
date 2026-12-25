// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// Starts the Rust Matrix library, once per run.
///
/// `lib/core/` is the only place that talks to that library: screens use the
/// classes here, so the library can change without touching them.
abstract class CoreLibrary {
  static Future<void>? _started;

  /// Only for the emulator test: the library's own log, to see why a
  /// connection fails.
  static bool logs = false;

  /// [prepare] does what the phone needs first (see `core_phone.dart`).
  static Future<void> start({Future<void> Function()? prepare}) =>
      _started ??= _start(prepare).onError<Object>((e, s) {
        // the next try starts over
        _started = null;
        Error.throwWithStackTrace(e, s);
      });

  static bool _on = false;

  static Future<void> _start(Future<void> Function()? prepare) async {
    if (_on) return;
    await prepare?.call();
    rust.ensureInitialized();
    rust.initPlatform(
      config: rust.TracingConfiguration(
        logLevel: logs ? rust.LogLevel.debug : rust.LogLevel.error,
        traceLogPacks: [],
        extraTargets: [],
        // no logs at all: even at "error" the library also writes who
        // talks to whom, and that never belongs in the phone's log
        writeToStdoutOrSystem: logs,
      ),
      useLightweightTokioRuntime: false,
    );
    _on = true;
  }
}
