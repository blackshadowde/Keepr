// SPDX-License-Identifier: AGPL-3.0-or-later

/// Keys and fingerprints in groups of four, easier to compare by eye.
extension BeautifyStringExtension on String {
  static final _four = RegExp('.{4}');
  static final _sixteen = RegExp('.{16}');

  String get beautifiedOneLine =>
      replaceAllMapped(_four, (four) => '${four[0]} ');

  /// Four groups to a line.
  String get beautified =>
      replaceAllMapped(_sixteen, (line) => '${line[0]!.beautifiedOneLine}\n')
          .replaceAllMapped(
            // the last line, when it isn't full
            RegExp(r'[^\n]+$'),
            (rest) => rest[0]!.beautifiedOneLine,
          );
}
