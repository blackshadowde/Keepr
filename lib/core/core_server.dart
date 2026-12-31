// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'core_online.dart';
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

/// One of the account's rules for what notifies.
class CoreRule {
  /// override, content, room, sender or underride: which comes first.
  final String kind;

  /// The server's own ones start with ".m.", one for a chat or a person is
  /// called like its address.
  final String id;
  final bool on;

  /// It keeps quiet instead of notifying.
  final bool quiet;
  const CoreRule({
    required this.kind,
    required this.id,
    required this.on,
    this.quiet = false,
  });

  /// Made for one chat or one person.
  bool get own => id.startsWith('!') || id.startsWith('@');
}

/// An email address or phone number of the account.
class CoreAddress {
  final String address;
  final bool phone;
  const CoreAddress(this.address, {this.phone = false});
}

/// What the library has no words for: the account's sign-ins and its
/// password. Asks the server directly, with the account's own access (none
/// for a new account).
class CoreServer {
  final Uri _base;
  final String Function()? _token;

  /// Has the library renew an access that ran out.
  final Future<void> Function()? _renew;
  final String _user;

  CoreServer({
    required String address,
    String Function()? token,
    Future<void> Function()? renew,
    String user = '',
  }) : _base = Uri.parse(address),
       _token = token,
       _renew = renew,
       _user = user;

  Future<(int, Map<String, Object?>)> _ask(
    String method,
    List<String> path, [
    Map<String, Object?>? body,
  ]) async {
    final got = await ask(method, path, body: body);
    if (got.$1 != 401 || got.$2['errcode'] != 'M_UNKNOWN_TOKEN') return got;
    final before = _token?.call();
    await _renew?.call();
    return before == _token?.call() ? got : ask(method, path, body: body);
  }

  Future<(int, Map<String, Object?>)> ask(
    String method,
    List<String> path, {
    Map<String, Object?>? body,
    Map<String, String>? query,
  }) async {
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
          queryParameters: query,
        ),
      );
      // the access goes to this server only
      q.followRedirects = false;
      final token = _token?.call();
      if (token != null) {
        q.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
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

  static CoreProblem problem(int status, Map<String, Object?> j) {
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
      'M_THREEPID_IN_USE' => CoreTrouble.emailTaken,
      'M_THREEPID_AUTH_FAILED' => CoreTrouble.emailWaits,
      'M_LIMIT_EXCEEDED' => CoreTrouble.tooMany,
      'M_UNKNOWN_TOKEN' => CoreTrouble.signedOut,
      'M_UNRECOGNIZED' => CoreTrouble.elsewhere,
      _ => CoreTrouble.other,
    }, '$status $code ${j['error'] ?? ''}');
  }

  Future<Map<String, Object?>> _get(List<String> path) async {
    final (status, j) = await _ask('GET', path);
    if (status != 200) throw problem(status, j);
    return j;
  }

  /// Something the server wants the password for. Without one it says so
  /// ([CoreTrouble.needsPassword]).
  Future<Map<String, Object?>> _proven(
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
    if (status != 200) throw problem(status, j);
    return j;
  }

  /// Makes a chat with everything set from the start; gives its id.
  Future<String> newRoom(Map<String, Object?> how) async {
    final (status, j) = await _ask('POST', ['v3', 'createRoom'], how);
    final id = j['room_id'];
    if (status != 200 || id is! String) throw problem(status, j);
    return id;
  }

  /// A one-time code that signs in another device, and how long it works.
  Future<({String code, Duration time})> code({String? password}) async {
    final j = await _proven(['v1', 'login', 'get_token'], const {}, password);
    return (
      code: '${j['login_token']}',
      time: Duration(milliseconds: (j['expires_in_ms'] as num?)?.toInt() ?? 0),
    );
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
    if (status != 200) throw problem(status, j);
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

  /// Tells others you're there. The server forgets it after half a minute.
  Future<void> here() async {
    final (status, j) = await _ask(
      'PUT',
      ['v3', 'presence', _user, 'status'],
      {'presence': 'online'},
    );
    if (status != 200) throw problem(status, j);
  }

  /// Whether someone is there. Null where the server doesn't tell.
  Future<CorePresence?> online(String person) async {
    final (status, j) = await _ask('GET', ['v3', 'presence', person, 'status']);
    if (status == 403 || status == 404) return null;
    if (status != 200) throw problem(status, j);
    final ago = j['last_active_ago'];
    return CorePresence(
      online: j['presence'] == 'online' || j['currently_active'] == true,
      away: j['presence'] == 'unavailable',
      seen: ago is int
          ? DateTime.now().subtract(Duration(milliseconds: ago))
          : null,
    );
  }

  /// Where calls can be held: what the server says, else its public card.
  Future<List<String>> callPlaces() async {
    List<String> from(Object? all, String key) => [
      if (all is List)
        for (final p in all)
          if (p is Map && p['type'] == 'livekit' || p is Map && p['type'] == 'm.livekit')
            if ((p as Map)[key] case final String url) url,
    ];
    final (status, j) = await _ask('GET', [
      'unstable',
      'org.matrix.msc4143',
      'rtc',
      'transports',
    ]);
    if (status == 200) {
      final some = [
        ...from(j['rtc_transports'] ?? j['transports'], 'livekit_service_url'),
        ...from(j['transports'], 'url'),
      ];
      if (some.isNotEmpty) return some;
    }
    final (found, card) = await _web(
      'GET',
      Uri.https(_user.substring(_user.indexOf(':') + 1), '/.well-known/matrix/client'),
    );
    final foci = found == 200 ? card['org.matrix.msc4143.rtc_foci'] : null;
    return from(foci is Map ? [foci] : foci, 'livekit_service_url');
  }

  /// Asks each of [places] for the way into a chat's call. They only learn
  /// who you are, by a word of your server that's good for nothing else.
  Future<({String url, String pass})> callPass(
    String chat,
    String device,
    Iterable<String> places,
  ) async {
    final (status, who) = await _ask(
      'POST',
      ['v3', 'user', _user, 'openid', 'request_token'],
      {},
    );
    if (status != 200) throw problem(status, who);
    for (final place in places) {
      try {
        final (status, j) = await _web(
          'POST',
          Uri.parse('${place.replaceAll(RegExp(r'/+$'), '')}/sfu/get'),
          {'room': chat, 'openid_token': who, 'device_id': device},
        );
        final url = j['url'], pass = j['jwt'];
        if (status == 200 && url is String && pass is String) {
          return (url: url, pass: pass);
        }
      } catch (_) {
        // the next one
      }
    }
    throw const CoreProblem(CoreTrouble.other, 'No call server let us in');
  }

  /// Another server: never with the account's access.
  static Future<(int, Map<String, Object?>)> _web(
    String method,
    Uri at, [
    Map<String, Object?>? body,
  ]) async {
    final web = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final q = await web.openUrl(method, at);
      if (body != null) {
        q.headers.contentType = ContentType.json;
        q.add(utf8.encode(jsonEncode(body)));
      }
      final a = await q.close();
      final words = await utf8.decodeStream(a);
      final j = a.statusCode == 200 ? jsonDecode(words) : null;
      return (a.statusCode, j is Map<String, Object?> ? j : <String, Object?>{});
    } finally {
      web.close(force: true);
    }
  }

  Future<List<({String app, String key, String? gateway})>> pushers() async {
    final all = (await _get(['v3', 'pushers']))['pushers'];
    return [
      if (all is List)
        for (final p in all.whereType<Map<String, Object?>>())
          (
            app: '${p['app_id']}',
            key: '${p['pushkey']}',
            gateway: switch (p['data']) {
              {'url': final String url} => url,
              _ => null,
            },
          ),
    ];
  }

  /// Every rule for what notifies, in the server's order.
  Future<List<CoreRule>> rules() async {
    final all = (await _get(['v3', 'pushrules', '']))['global'];
    return [
      if (all is Map)
        for (final kind in ['override', 'content', 'room', 'sender', 'underride'])
          if (all[kind] case final List<Object?> some)
            for (final r in some.whereType<Map<String, Object?>>())
              CoreRule(
                kind: kind,
                id: '${r['rule_id']}',
                on: r['enabled'] == true,
                quiet: switch (r['actions']) {
                  final List<Object?> a =>
                    a.isEmpty || a.contains('dont_notify'),
                  _ => false,
                },
              ),
    ];
  }

  Future<void> setRule(CoreRule r, bool on) async {
    final (status, j) = await _ask(
      'PUT',
      ['v3', 'pushrules', 'global', r.kind, r.id, 'enabled'],
      {'enabled': on},
    );
    if (status != 200) throw problem(status, j);
  }

  /// Only for rules someone made, not the server's own.
  Future<void> dropRule(CoreRule r) async {
    final (status, j) = await _ask('DELETE', [
      'v3',
      'pushrules',
      'global',
      r.kind,
      r.id,
    ]);
    // gone already is fine
    if (status != 200 && status != 404) throw problem(status, j);
  }

  /// Where the server can write to when the password is lost.
  Future<List<CoreAddress>> addresses() async {
    final all = (await _get(['v3', 'account', '3pid']))['threepids'];
    return [
      if (all is List)
        for (final a in all.whereType<Map<String, Object?>>())
          CoreAddress('${a['address']}', phone: a['medium'] != 'email'),
    ];
  }

  /// Sends a link to [email]. [secret] is made up for this one time; the
  /// answer goes with it into [addEmail].
  Future<String> writeEmail(String email, String secret) async {
    final (status, j) = await _ask(
      'POST',
      ['v3', 'account', '3pid', 'email', 'requestToken'],
      {'client_secret': secret, 'email': email, 'send_attempt': 1},
    );
    final sid = j['sid'];
    if (status != 200 || sid is! String) throw problem(status, j);
    return sid;
  }

  /// Once the link was opened.
  Future<void> addEmail(String sid, String secret, {String? password}) =>
      _proven(
        ['v3', 'account', '3pid', 'add'],
        {'sid': sid, 'client_secret': secret},
        password,
      );

  Future<void> dropAddress(CoreAddress a) async {
    final (status, j) = await _ask('POST', ['v3', 'account', '3pid', 'delete'], {
      'address': a.address,
      'medium': a.phone ? 'msisdn' : 'email',
    });
    if (status != 200) throw problem(status, j);
  }

  /// Closes the account for good. Others are asked to forget its messages.
  Future<void> end({String? password}) =>
      _proven(['v3', 'account', 'deactivate'], {'erase': true}, password);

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
