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

  /// Not again right after it didn't work (no connection). Shorter than the
  /// time between two tries, or one emoji could keep all others waiting.
  static DateTime _failed = DateTime(0);

  static bool knows(String code) => _known.containsKey(code);
  static File? known(String code) => _known[code];

  /// For tests.
  static Future<http.Response> Function(Uri url) fetch = (url) =>
      http.get(url).timeout(const Duration(seconds: 30));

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
