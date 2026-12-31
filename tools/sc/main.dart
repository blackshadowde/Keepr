import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:vibe/utils/custom_http_client.dart';
import 'package:vibe/utils/system_proxy.dart';

const servers = ['matrix.org', 'matrix-client.matrix.org', 'account.matrix.org',
  'unredacted.org', 'matrix.unredacted.org', 'matrix.4d2.org',
  'matrix.tchncs.de', 'mozilla.modular.im', 'nope.chat', 'servers.joinmatrix.org'];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ColoredBox(color: Colors.white));
  await SystemProxy.start();
  final log = <String>[];
  void say(String s) { log.add(s); print('SCHECK $s'); }
  Future<void> run(String name, http.Client Function() make) async {
    for (final s in servers) {
      final c = make();
      final w = Stopwatch()..start();
      try {
        final r = await c.get(Uri.https(s, s.startsWith('servers') ? '/servers.json' : '/.well-known/matrix/client'))
            .timeout(const Duration(seconds: 25));
        say('$name $s ok ${r.statusCode} ${w.elapsedMilliseconds}ms');
      } catch (e) {
        say('$name $s FAILED ${e.runtimeType} $e'.replaceAll('\n', ' '));
      }
      c.close();
    }
  }
  await run('keepr', CustomHttpClient.createHTTPClient);
  await run('plain', http.Client.new);
  for (final s in servers) {
    try {
      final k = await SecureSocket.connect(s, 443, timeout: const Duration(seconds: 15), onBadCertificate: (_) => true);
      say('cert $s ${k.peerCertificate?.issuer.replaceAll('\n', ' ')} until ${k.peerCertificate?.endValidity}');
      k.destroy();
    } catch (e) { say('cert $s $e'); }
  }
  say('DONE');
}
