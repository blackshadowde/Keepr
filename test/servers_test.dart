import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:matrix/matrix.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  HttpOverrides.global = null;
  for (final s in ['matrix.org', 'matrix.unredacted.org', 'unredacted.org',
      '4d2.org', 'tchncs.de', 'mozilla.org', 'envs.net', 'nope.chat']) {
    test(s, () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(singleInstance: false));
      final c = Client('t $s',
          database: await MatrixSdkDatabase.init('t $s', database: db),
          httpClient: IOClient(HttpClient()),
          supportedLoginTypes: {'m.login.password', 'm.login.sso'});
      for (final meta in [false, true]) {
        final w = Stopwatch()..start();
        try {
          final (d, v, f, m) = await c.checkHomeserver(Uri.https(s),
              fetchAuthMetadata: meta).timeout(const Duration(seconds: 40));
          print('RESULT $s meta=$meta ok ${w.elapsedMilliseconds}ms at ${c.homeserver} '
              '${v.versions.last} flows=${f.map((x) => x.type)} meta=${m != null}');
        } catch (e, st) {
          print('RESULT $s meta=$meta FAILED ${e.runtimeType} $e');
          print(st.toString().split('\n').take(6).join('\n'));
        }
      }
    });
  }
}
