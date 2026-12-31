// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:vibe/utils/custom_http_client.dart';

/// Why a server didn't answer, in plain words. "Check your internet" is only
/// said when nothing else can be reached either.
class VibeServerTrouble {
  final String title, detail;

  /// The server itself wasn't reached, so trying again can help.
  final bool unreached;
  const VibeServerTrouble(this.title, this.detail, {this.unreached = true});

  String get line => '$title. $detail';

  static bool isUnreached(Object e) {
    final s = '$e';
    return e is TimeoutException ||
        s.contains('SocketException') ||
        s.contains('HandshakeException') ||
        s.contains('ClientException') ||
        s.contains('HttpException');
  }

  /// [host] is the server that was asked, [elsewhere] whether other places on
  /// the internet can be reached (asked only when needed).
  static Future<VibeServerTrouble> of(
    Object e,
    String host, {
    Future<bool> Function()? elsewhere,
  }) async {
    final s = '$e';
    if (s.contains('CERTIFICATE_VERIFY_FAILED')) {
      return VibeServerTrouble(
        "$host can't be trusted on this connection",
        "Check the phone's date and time, or try another network.",
      );
    }
    if (!isUnreached(e)) {
      // it answered, only not as a Matrix server
      return VibeServerTrouble(
        "$host doesn't look like a Matrix server",
        'Check the name of the server.',
        unreached: false,
      );
    }
    if (!await (elsewhere ?? () => _elsewhere(host))()) {
      return const VibeServerTrouble(
        'No internet',
        'Check your connection, then try again.',
      );
    }
    if (s.contains('Failed host lookup')) {
      return VibeServerTrouble(
        "This network can't find $host",
        'Your internet works. Check the name, or try another network.',
      );
    }
    return VibeServerTrouble(
      "This network doesn't get through to $host",
      'Your internet works. Try another network, like mobile data or Wi-Fi.',
    );
  }

  /// Does anything else answer? Two places that have nothing to do with each
  /// other, and neither is the server asked for.
  static Future<bool> _elsewhere(String host) async {
    final places = [
      'get-keepr.github.io',
      'matrix.unredacted.org',
      'matrix.org',
    ].where((p) => p != host).take(2);
    Future<bool> ask(String place) async {
      final client = CustomHttpClient.createHTTPClient();
      try {
        await client
            .head(Uri.https(place, '/'))
            .timeout(const Duration(seconds: 6));
        return true;
      } catch (_) {
        return false;
      } finally {
        client.close();
      }
    }

    return (await Future.wait(places.map(ask))).any((there) => there);
  }
}
