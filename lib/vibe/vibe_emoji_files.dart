// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// The emoji animations on the phone: each is fetched once and kept, so it
/// moves at once the next time, also without a connection.
abstract class VibeEmojiFiles {
  static const _at = 'https://fonts.gstatic.com/s/e/notoemoji/latest';

  /// What's known: the file, or null for an emoji that has no animation.
  static final _known = <String, File?>{};
  static final _going = <String, Future<File?>>{};
  static Directory? _folder;

  /// The ones people send most come with Keepr, smaller: they move at once,
  /// also without a connection or on a slow one.
  static const _with = {
    '1f602', '2764', '1f923', '1f44d', '1f62d', '1f64f',
    '1f618', '1f970', '1f60d', '1f60a', '1f389', '1f601',
    '1f495', '1f97a', '1f605', '1f525', '1f644', '1f606',
    '1f917', '1f609', '1f914', '1f631', '1f622', '1f60e',
    '1f60b', '1f61c', '1f621', '1f634', '1f633', '1f62e',
    '1f614', '1f60f', '1f642', '1f643', '1f600', '1f603',
    '1f604', '263a', '1f973', '1f929', '1f92d', '1f480',
    '1f440', '1f44b', '1f44f', '1f4aa', '1f91d', '1f44c',
    '270c', '1f44e', '1f91e', '1f499', '1f49a', '1f49b',
    '1f49c', '1f5a4', '1f90d', '1f494', '1f496', '1f48b',
    '1f490', '1f339', '2728', '1f4af', '2615', '1f382',
    '1f972',
  };

  /// The one that comes with Keepr, if there is one.
  static String? own(String emoji) {
    final code = emoji.runes
        .where((r) => r != 0xFE0F)
        .map((r) => r.toRadixString(16))
        .join('_');
    return _with.contains(code) ? 'assets/emoji/$code.webp' : null;
  }

  /// Not again right after it didn't work (no connection). Shorter than the
  /// time between two tries, or one emoji could keep all others waiting.
  static DateTime _failed = DateTime(0);

  static bool knows(String code) => _known.containsKey(code);
  static File? known(String code) => _known[code];

  /// For tests.
  static Future<http.Response> Function(Uri url) fetch = (url) =>
      // up to 1.3 MB: a slow connection needs its time
      http.get(url).timeout(const Duration(minutes: 4));

  /// The animation of the first of [codes] that has one. Null with [knows]
  /// still false: couldn't be asked now, try again later.
  static Future<File?> get(List<String> codes) async {
    for (final c in codes) {
      // (the braces matter: handing back what's removed would make it wait
      // for itself, and no emoji ever moved the first time)
      final f = await (_going[c] ??= _one(c).whenComplete(() {
        _going.remove(c);
      }));
      if (f != null || !knows(c)) return f;
    }
    return null;
  }

  static Future<File?> _one(String code) async {
    if (knows(code)) return _known[code];
    try {
      final folder = _folder ??= await Directory(
        '${(await getApplicationSupportDirectory()).path}/emoji',
      ).create(recursive: true);
      final file = File('${folder.path}/$code.webp');
      if (await file.exists()) {
        // an empty one stands for "has none"
        return _known[code] = await file.length() > 0 ? file : null;
      }
      if (DateTime.now().difference(_failed).inSeconds < 5) return null;
      final a = await fetch(Uri.parse('$_at/$code/512.webp'));
      if (a.statusCode >= 400 && a.statusCode < 500 && a.statusCode != 404) {
        // refused: not again until Keepr restarts, and the others don't wait for it
        return _known[code] = null;
      }
      if (a.statusCode == 404) {
        await file.writeAsBytes(const []);
        return _known[code] = null;
      }
      final b = a.bodyBytes;
      // a picture, not a page of a network that wants a sign-in first
      final webp =
          b.length > 12 &&
          String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(b.sublist(8, 12)) == 'WEBP';
      if (a.statusCode != 200 || !webp) throw const HttpException('No emoji');
      // whole or not at all
      final part = File('${file.path}.part');
      await part.writeAsBytes(b);
      return _known[code] = await part.rename(file.path);
    } catch (_) {
      _failed = DateTime.now();
      return null;
    }
  }
}
