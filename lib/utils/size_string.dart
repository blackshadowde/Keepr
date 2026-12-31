// SPDX-License-Identifier: AGPL-3.0-or-later

/// A file's size in words: 830 Bytes, 4.2 MB.
extension SizeString on num {
  static const _units = ['KB', 'MB', 'GB'];

  String get sizeString {
    if (this < 1000) return '${round()} Bytes';
    var size = this / 1000;
    var unit = 0;
    while (size >= 1000 && unit < _units.length - 1) {
      size /= 1000;
      unit++;
    }
    return '${(size * 10).round() / 10} ${_units[unit]}';
  }
}
