// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

/// What went wrong, in a form a screen can put into words.
enum CoreTrouble {
  noServer,
  oldServer,
  wrongPassword,
  wrongKey,

  /// The server wants the password for this.
  needsPassword,
  weakPassword,

  /// For a new account.
  nameTaken,
  badName,
  emailTaken,

  /// The link in the email wasn't opened yet.
  emailWaits,

  /// The server takes no new accounts from apps.
  closed,

  /// Not a key file, or not its password.
  badFile,

  /// The person stopped it.
  cancelled,

  /// Only possible on the server's own page.
  elsewhere,
  tooMany,
  signedOut,
  offline,
  other,
}

class CoreProblem implements Exception {
  final CoreTrouble kind;

  /// The library's own words, for a report.
  final String detail;

  const CoreProblem(this.kind, this.detail);

  factory CoreProblem.from(Object e) {
    if (e is CoreProblem) return e;
    if (e is rust.ClientBuildException) {
      return CoreProblem(switch (e) {
        rust.ClientBuildException.invalidServerName ||
        rust.ClientBuildException.serverUnreachable ||
        rust.ClientBuildException.wellKnownLookupFailed ||
        rust.ClientBuildException.wellKnownDeserializationError =>
          CoreTrouble.noServer,
        rust.ClientBuildException.slidingSync ||
        rust.ClientBuildException.slidingSyncVersion => CoreTrouble.oldServer,
        _ => CoreTrouble.other,
      }, 'Setting up: ${e.name}');
    }
    if (e is rust.MatrixApiClientException) {
      return CoreProblem(switch (e.code) {
        'M_FORBIDDEN' => CoreTrouble.wrongPassword,
        'M_LIMIT_EXCEEDED' => CoreTrouble.tooMany,
        'M_UNKNOWN_TOKEN' => CoreTrouble.signedOut,
        _ => CoreTrouble.other,
      }, '${e.code}: ${e.msg}');
    }
    if (e is rust.GenericClientException) {
      final m = e.msg.toLowerCase();
      final net =
          m.contains('error sending request') ||
          m.contains('connection') ||
          m.contains('timed out');
      return CoreProblem(net ? CoreTrouble.offline : CoreTrouble.other, e.msg);
    }
    return CoreProblem(CoreTrouble.other, '$e');
  }

  @override
  String toString() => '${kind.name} ($detail)';
}
