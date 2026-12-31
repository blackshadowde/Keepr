// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:vibe/vibe/vibe_emoji_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the common ones come with Keepr', () async {
    for (final e in ['\u{1F602}', '\u2764\uFE0F', '\u{1F44B}']) {
      final own = VibeEmojiFiles.own(e);
      expect(own, isNotNull);
      final codec = await ui.instantiateImageCodec(
        File(own!).readAsBytesSync(),
      );
      expect(codec.frameCount, greaterThan(5));
    }
    expect(VibeEmojiFiles.own('\u{1F9E6}'), isNull);
  });

  test('one emoji the server refuses never holds up the others', () async {
    final dir = await Directory.systemTemp.createTemp('emoji');
    addTearDown(() => dir.delete(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    final webp = Uint8List.fromList([
      ...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits, 1, //
    ]);
    VibeEmojiFiles.fetch = (url) async => switch (url.pathSegments[4]) {
      'bad' => http.Response('', 403),
      'gone' => http.Response('', 404),
      _ => http.Response.bytes(webp, 200),
    };
    expect(await VibeEmojiFiles.get(['bad']), isNull);
    expect(VibeEmojiFiles.knows('bad'), isTrue);
    expect(await VibeEmojiFiles.get(['gone', '1f600']), isNotNull);
    expect(VibeEmojiFiles.known('1f600')!.lengthSync(), webp.length);
  });
}
