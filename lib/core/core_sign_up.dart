// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'core_problem.dart';
import 'core_server.dart';

/// What a server may want to know before it makes an account. Every answer of
/// "no" (false or null) stops it.
abstract class CoreSignUpAsks {
  /// Its own rules, to read and accept.
  Future<bool> rules(List<({String name, Uri url})> all);

  /// An invite code. [again]: the last one wasn't right.
  Future<String?> code({required bool again});

  /// An email address, when none was given.
  Future<String?> email();

  /// A link went to [email]: true once it was opened.
  Future<bool> confirmed(String email, {required bool again});

  /// A step on the server's own page ([robot]: to show you're no robot).
  /// True once it's done.
  Future<bool> page(Uri url, {required bool robot});
}

/// Makes a new account on a server. Signing in with it comes after.
class CoreSignUp {
  final CoreServer _server;
  final Uri _base;
  CoreSignUp(String address)
    : _server = CoreServer(address: address),
      _base = Uri.parse(address);

  static const _dummy = 'm.login.dummy',
      _rules = 'm.login.terms',
      _code = 'm.login.registration_token',
      _mail = 'm.login.email.identity',
      _robot = 'm.login.recaptcha';
  static const _known = {_dummy, _rules, _code, _mail};

  static CoreProblem _problem(int status, Map<String, Object?> j) {
    final code = '${j['errcode'] ?? ''}';
    final kind = switch (code) {
      'M_USER_IN_USE' || 'M_EXCLUSIVE' => CoreTrouble.nameTaken,
      'M_INVALID_USERNAME' => CoreTrouble.badName,
      'M_THREEPID_IN_USE' => CoreTrouble.emailTaken,
      'M_FORBIDDEN' || 'M_UNRECOGNIZED' => CoreTrouble.closed,
      _ => null,
    };
    return kind == null
        ? CoreServer.problem(status, j)
        : CoreProblem(kind, '$status $code ${j['error'] ?? ''}');
  }

  /// Throws when nobody new can have this [name], or nobody new can come.
  Future<void> free(String name) async {
    final (status, j) = await _server.ask(
      'GET',
      ['v3', 'register', 'available'],
      query: {'username': name},
    );
    if (status == 200) return;
    final p = _problem(status, j);
    // anything else is for the sign-up itself to say
    if (const {
      CoreTrouble.nameTaken,
      CoreTrouble.badName,
      CoreTrouble.closed,
    }.contains(p.kind)) {
      throw p;
    }
  }

  Future<void> make({
    required String name,
    required String password,
    required CoreSignUpAsks asks,
    String email = '',
  }) async {
    final secret = _secret();
    String? sid, last;
    var same = 0;
    Map<String, Object?>? auth;
    for (;;) {
      final (status, j) = await _server.ask('POST', ['v3', 'register'], body: {
        'username': name,
        'password': password,
        // signing in is the next step, with keys of its own
        'inhibit_login': true,
        'auth': ?auth,
      });
      if (status == 200) return;
      final session = j['session'], flows = j['flows'];
      if (status != 401 || session is! String || flows is! List) {
        throw _problem(status, j);
      }
      final stage = next(flows, j['completed']);
      if (stage == null) throw CoreProblem(CoreTrouble.closed, 'No way in');
      same = stage == last ? same + 1 : 0;
      last = stage;
      if (same > 6) throw CoreProblem(CoreTrouble.other, 'Stuck at $stage');
      const no = CoreProblem(CoreTrouble.cancelled, '');
      final params = j['params'];
      final about = params is Map ? params[stage] : null;
      switch (stage) {
        case _dummy:
          auth = {'type': _dummy, 'session': session};
        case _rules:
          if (!await asks.rules(_links(about))) throw no;
          auth = {'type': _rules, 'session': session};
        case _code:
          final code = await asks.code(again: same > 0);
          if (code == null || code.isEmpty) throw no;
          auth = {'type': _code, 'session': session, 'token': code};
        case _mail:
          if (email.isEmpty) email = await asks.email() ?? '';
          if (email.isEmpty) throw no;
          sid ??= await _write(email, secret);
          if (!await asks.confirmed(email, again: same > 0)) throw no;
          auth = {
            'type': _mail,
            'session': session,
            'threepid_creds': {'sid': sid, 'client_secret': secret},
          };
        default:
          final own = about is Map ? about['url'] : null;
          final url = own is String ? Uri.tryParse(own) : null;
          final done = await asks.page(
            url != null && url.isScheme('https')
                ? url
                : _base.replace(
                    path: '/_matrix/client/v3/auth/$stage/fallback/web',
                    queryParameters: {'session': session},
                  ),
            robot: stage == _robot,
          );
          if (!done) throw no;
          auth = {'session': session};
      }
    }
  }

  Future<String> _write(String email, String secret) async {
    final (status, j) = await _server.ask(
      'POST',
      ['v3', 'register', 'email', 'requestToken'],
      body: {'client_secret': secret, 'email': email, 'send_attempt': 1},
    );
    final sid = j['sid'];
    if (status != 200 || sid is! String) throw _problem(status, j);
    return sid;
  }

  /// The next thing to do, on the way with the fewest web pages.
  static String? next(List<Object?> flows, Object? completed) {
    final done = {if (completed is List) ...completed.whereType<String>()};
    final ways = [
      for (final f in flows)
        if (f is Map && f['stages'] is List)
          (f['stages'] as List).whereType<String>().toList(),
    ];
    ways.removeWhere((w) => !w.toSet().containsAll(done));
    int pages(List<String> w) => w.where((s) => !_known.contains(s)).length;
    ways.sort((a, b) {
      final c = pages(a).compareTo(pages(b));
      return c != 0 ? c : a.length.compareTo(b.length);
    });
    return ways.firstOrNull?.where((s) => !done.contains(s)).firstOrNull;
  }

  static List<({String name, Uri url})> _links(Object? about) {
    final all = about is Map ? about['policies'] : null;
    final out = <({String name, Uri url})>[];
    if (all is! Map) return out;
    for (final p in all.values.whereType<Map>()) {
      // in English, or whatever there is
      final text = p['en'] ?? p.values.whereType<Map>().firstOrNull;
      if (text is! Map) continue;
      final url = Uri.tryParse('${text['url'] ?? ''}');
      if (url == null || !url.isScheme('https')) continue;
      final name = text['name'];
      out.add((name: name is String ? name : url.host, url: url));
    }
    return out;
  }

  static String _secret() {
    const c = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final r = Random.secure();
    return List.generate(32, (_) => c[r.nextInt(c.length)]).join();
  }
}
