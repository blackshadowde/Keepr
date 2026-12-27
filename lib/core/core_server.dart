// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'core_problem.dart';

/// One place where the account is signed in.
class CoreSignIn {
  final String id;
  final String? name;
  final DateTime? seen;

  /// Its owner has confirmed it (it gets keys for encrypted messages).
  final bool confirmed;

  /// This very device.
  final bool here;
  const CoreSignIn({
    required this.id,
    this.name,
    this.seen,
    this.confirmed = false,
    this.here = false,
  });
}

/// What the library has no words for: the account's sign-ins and its
/// password. Asks the server directly, with the account's own access.
class CoreServer {
  final Uri _base;
  final String _token;
  final String _user;

  CoreServer({
    required String address,
    required String token,
    required String user,
  }) : _base = Uri.parse(address),
       _token = token,
       _user = user;

  Future<(int, Map<String, Object?>)> _ask(
    String method,
    List<String> path, [
    Map<String, Object?>? body,
  ]) async {
    final web = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final q = await web.openUrl(
        method,
        _base.replace(
          pathSegments: [
            ..._base.pathSegments.where((s) => s.isNotEmpty),
            '_matrix',
            'client',
            ...path,
          ],
        ),
      );
      // the access goes to this server only
      q.followRedirects = false;
      q.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
      if (body != null) {
        q.headers.contentType = ContentType.json;
        q.add(utf8.encode(jsonEncode(body)));
      }
      final a = await q.close().timeout(const Duration(seconds: 60));
      final text = await utf8.decodeStream(a);
      Object? j;
      try {
        j = jsonDecode(text);
      } catch (_) {}
      return (
        a.statusCode,
        j is Map<String, Object?> ? j : const <String, Object?>{},
      );
    } on IOException catch (e) {
      // the kind only: the text could hold the address and more
      throw CoreProblem(CoreTrouble.offline, '${e.runtimeType}');
    } on TimeoutException {
      throw const CoreProblem(CoreTrouble.offline, 'No answer');
    } finally {
      web.close(force: true);
    }
  }

  static CoreProblem _problem(int status, Map<String, Object?> j) {
    final code = '${j['errcode'] ?? ''}';
    return CoreProblem(switch (code) {
      'M_FORBIDDEN' => CoreTrouble.wrongPassword,
      'M_WEAK_PASSWORD' ||
      'M_PASSWORD_TOO_SHORT' ||
      'M_PASSWORD_NO_DIGIT' ||
      'M_PASSWORD_NO_SYMBOL' ||
      'M_PASSWORD_NO_UPPERCASE' ||
      'M_PASSWORD_NO_LOWERCASE' ||
      'M_PASSWORD_IN_DICTIONARY' => CoreTrouble.weakPassword,
      'M_LIMIT_EXCEEDED' => CoreTrouble.tooMany,
      'M_UNKNOWN_TOKEN' => CoreTrouble.signedOut,
      'M_UNRECOGNIZED' => CoreTrouble.elsewhere,
      _ => CoreTrouble.other,
    }, '$status $code ${j['error'] ?? ''}');
  }

  Future<Map<String, Object?>> _get(List<String> path) async {
    final (status, j) = await _ask('GET', path);
    if (status != 200) throw _problem(status, j);
    return j;
  }

  /// Something the server wants the password for. Without one it says so
  /// ([CoreTrouble.needsPassword]).
  Future<void> _proven(
    List<String> path,
    Map<String, Object?> body,
    String? password,
  ) async {
    var (status, j) = await _ask('POST', path, body);
    final flows = j['flows'];
    if (status == 401 && flows is List) {
      final plain = flows.any((f) {
        final s = f is Map ? f['stages'] : null;
        return s is List && s.length == 1 && s.single == 'm.login.password';
      });
      // only on the server's own page
      if (!plain) {
        throw const CoreProblem(CoreTrouble.elsewhere, 'No password step');
      }
      if (password == null) {
        throw const CoreProblem(CoreTrouble.needsPassword, '');
      }
      (status, j) = await _ask('POST', path, {
        ...body,
        'auth': {
          'type': 'm.login.password',
          'identifier': {'type': 'm.id.user', 'user': _user},
          'password': password,
          if (j['session'] case final String s) 'session': s,
        },
      });
    }
    if (status != 200) throw _problem(status, j);
  }

  /// Everywhere the account is signed in, the last used first.
  Future<List<CoreSignIn>> signIns() async {
    final all = (await _get(['v3', 'devices']))['devices'];
    return [
      if (all is List)
        for (final d in all.whereType<Map<String, Object?>>())
          CoreSignIn(
            id: '${d['device_id']}',
            name: d['display_name'] as String?,
            seen: switch (d['last_seen_ts']) {
              final int t => DateTime.fromMillisecondsSinceEpoch(t),
              _ => null,
            },
          ),
    ]..sort(
      (a, b) => (b.seen ?? DateTime(0)).compareTo(a.seen ?? DateTime(0)),
    );
  }

  Future<void> rename(String device, String name) async {
    final (status, j) = await _ask('PUT', ['v3', 'devices', device], {
      'display_name': name,
    });
    if (status != 200) throw _problem(status, j);
  }

  /// Signs those devices out.
  Future<void> signOut(List<String> devices, {String? password}) =>
      _proven(['v3', 'delete_devices'], {'devices': devices}, password);

  Future<void> changePassword({
    required String now,
    required String next,
    required bool signOutOthers,
  }) => _proven(
    ['v3', 'account', 'password'],
    {'new_password': next, 'logout_devices': signOutOthers},
    now,
  );

  /// The server's own page for the account, where it has one.
  Future<Uri?> page() async {
    for (final path in [
      ['v1', 'auth_metadata'],
      ['unstable', 'org.matrix.msc2965', 'auth_metadata'],
    ]) {
      final (status, j) = await _ask('GET', path);
      if (status != 200) continue;
      final at = Uri.tryParse('${j['account_management_uri'] ?? ''}');
      if (at != null && at.isScheme('https')) return at;
    }
    return null;
  }
}
