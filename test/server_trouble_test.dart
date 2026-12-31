import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vibe/vibe/vibe_server_trouble.dart';

void main() {
  Future<String> say(Object e, {bool elsewhere = true}) async =>
      (await VibeServerTrouble.of(
        e,
        'matrix.org',
        elsewhere: () async => elsewhere,
      )).title;

  test('only blames the internet when nothing else answers', () async {
    final lookup = const SocketException('Failed host lookup: matrix.org');
    expect(await say(lookup, elsewhere: false), 'No internet');
    expect(await say(lookup), "This network can't find matrix.org");
    expect(
      await say(TimeoutException('')),
      "This network doesn't get through to matrix.org",
    );
  });

  test('a certificate and a wrong address are said as they are', () async {
    expect(
      await say(const HandshakeException('CERTIFICATE_VERIFY_FAILED: x')),
      "matrix.org can't be trusted on this connection",
    );
    final wrong = await VibeServerTrouble.of(
      const FormatException('<html>'),
      'example.com',
    );
    expect(wrong.title, "example.com doesn't look like a Matrix server");
    expect(wrong.unreached, false);
  });
}
