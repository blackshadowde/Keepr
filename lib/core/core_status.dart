// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_quiet.dart';

/// What someone says they're up to, and their clock.
class CoreStatus {
  final String emoji;
  final String text;

  /// When it goes by itself.
  final DateTime? until;

  /// Minutes from UTC where they are; null when they don't say.
  final int? zone;
  final DateTime updated;

  /// All of it as it came: other Keepr versions put more in it (the song,
  /// the living portrait), and none of that may get lost.
  final Map<String, Object?> raw;

  CoreStatus(this.raw)
    : emoji = raw['emoji'] is String ? raw['emoji']! as String : '',
      text = raw['text'] is String ? (raw['text']! as String).trim() : '',
      until = raw['until'] is int
          ? DateTime.fromMillisecondsSinceEpoch(raw['until']! as int)
          : null,
      zone = raw['tz_offset'] is int ? raw['tz_offset']! as int : null,
      updated = DateTime.fromMillisecondsSinceEpoch(
        raw['updated'] is int ? raw['updated']! as int : 0,
      );

  bool get hidden => raw['hidden'] == true;

  /// There are words to show, and their time isn't up.
  bool get active =>
      text.isNotEmpty && (until == null || DateTime.now().isBefore(until!));

  /// The song they're listening to, while it plays.
  Map<String, Object?>? get song {
    final a = raw['activity'];
    return active && a is Map<String, Object?> && a['kind'] == 'listening'
        ? a
        : null;
  }

  /// There's something to show by their name: a song only when they want it
  /// there.
  bool get shows => active && song?['pill'] != false;

  /// Whether their picture is a living portrait, and where its eyes are.
  Object? get portrait => raw['portrait'];

  /// The time where they are.
  DateTime? get clock {
    final z = zone;
    return z == null ? null : DateTime.now().toUtc().add(Duration(minutes: z));
  }
}

/// Statuses go encrypted straight to the devices of the people you have
/// direct chats with, never into a chat. The same as today's Keepr sends, so
/// both understand each other.
class CoreStatuses implements rust.ToDeviceMessageListener {
  static const _type = 'chat.keepr.status', _ask = coreAsk;
  static const _what = 'status';

  final rust.Client _client;
  final String _me;

  /// The people you have direct chats with.
  final Set<String> Function() _people;

  /// May they see it (Settings)?
  bool Function(String person) mayShow = (_) => true;

  final Future<String?> Function() _load;
  final Future<void> Function(String) _save;

  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  Map<String, Map<String, Object?>> _all = {};

  /// Who had which one last, so nobody gets the same twice.
  Map<String, String> _sent = {};
  final _asked = <String>{};
  final _answered = <String, DateTime>{};
  rust.TaskHandle? _ear;
  Timer? _soon, _keep;
  bool _closed = false, _going = false;

  CoreStatuses(
    this._client,
    this._me,
    this._people, {
    required Future<String?> Function() load,
    required Future<void> Function(String) save,
  }) : _load = load,
       _save = save;

  CoreStatus? of(String person) {
    final c = _all[person];
    return c == null ? null : CoreStatus(c);
  }

  CoreStatus? get mine => of(_me);

  Future<void> open() async {
    // listening first: nothing that comes meanwhile is missed
    _ear = _client.subscribeToCustomToDeviceMessages(
      eventTypes: const [_type, _ask],
      listener: this,
    );
    try {
      final kept = await _load();
      if (kept != null) {
        final j = jsonDecode(kept) as Map<String, Object?>;
        _all = {
          for (final e in (j['all']! as Map<String, Object?>).entries)
            e.key: e.value! as Map<String, Object?>,
          ..._all,
        };
        // (what an older version kept as "sent" may never have gone out)
        _sent = Map<String, String>.from((j['went'] as Map?) ?? const {});
      }
    } catch (_) {
      // unreadable: people are asked again
    }
    if (_closed) return;
    _changes.add(null);
  }

  void close() {
    _closed = true;
    _soon?.cancel();
    _keep?.cancel();
    _ear?.cancel();
    _changes.close();
  }

  void _changed() {
    if (_closed) return;
    _changes.add(null);
    _keep ??= Timer(const Duration(milliseconds: 500), () {
      _keep = null;
      unawaited(
        _save(
          jsonEncode({'all': _all, 'went': _sent}),
        ).then((_) {}, onError: (_) {}),
      );
    });
  }

  @override
  void onMessage(rust.ToDeviceMessage message) {
    if (_closed) return;
    final from = message.senderId;
    // only what came encrypted, and from someone it can be about
    if (message.encryptionInfo?.senderId != from) return;
    if (from != _me && !_people().contains(from)) return;
    final Object? j;
    try {
      j = jsonDecode(message.content);
    } catch (_) {
      return;
    }
    if (j is! Map<String, Object?>) return;
    if (message.eventType == _ask) {
      if (j['what'] == _what) unawaited(_answer(from));
      return;
    }
    final had = _all[from], now = CoreStatus(j);
    // an older one arriving late doesn't replace a newer one
    if (had != null &&
        !now.hidden &&
        !CoreStatus(had).hidden &&
        now.updated.isBefore(CoreStatus(had).updated)) {
      return;
    }
    _all[from] = j;
    _changed();
  }

  Map<String, Object?> _out() {
    final now = DateTime.now();
    return {
      'emoji': '',
      'text': '',
      ...?_all[_me],
      'tz_offset': now.timeZoneOffset.inMinutes,
      'tz_name': now.timeZoneName,
    };
  }

  static const _nothing = {'emoji': '', 'text': '', 'hidden': true};

  Future<void> _answer(String who) async {
    final last = _answered[who], now = DateTime.now();
    if (last != null && now.difference(last).inSeconds < 60) return;
    _answered[who] = now;
    try {
      await _post(
        [who],
        _type,
        who == _me || mayShow(who) ? _out() : _nothing,
      );
    } catch (_) {
      // they ask again
      _answered.remove(who);
    }
  }

  Future<Set<String>> _post(
    Iterable<String> people,
    String type,
    Map<String, Object?> content,
  ) => coreQuietPost(_client, people, type, content);

  /// Your status, for everyone who may see it. Empty words clear it.
  Future<void> set({
    required String text,
    String emoji = '',
    DateTime? until,
  }) {
    final words = text.trim();
    return put({
      'emoji': words.isEmpty ? '' : emoji,
      'text': words,
      if (words.isNotEmpty) 'until': ?until?.millisecondsSinceEpoch,
    });
  }

  /// A whole status in place of yours: words, or the song you're playing.
  /// Your living portrait stays.
  Future<void> put(Map<String, Object?> content) async {
    _all[_me] = {
      'portrait': ?_all[_me]?['portrait'],
      ...content,
      'updated': DateTime.now().millisecondsSinceEpoch,
    };
    _changed();
    await _spread();
  }

  /// How your picture shows on your page: a living portrait, or the photo.
  Future<void> setPortrait(Map<String, Object?> portrait) => put({
    'emoji': '',
    'text': '',
    ...?_all[_me],
    'portrait': portrait,
  });

  /// A moment later: new people get your status, and missing ones are asked
  /// for. Cheap when there's nothing to do.
  void soon([Duration wait = const Duration(seconds: 4)]) {
    if (_closed) return;
    // a longer wait never puts off a shorter one
    final at = DateTime.now().add(wait);
    if ((_soon?.isActive ?? false) &&
        wait > const Duration(seconds: 10) &&
        _soonAt.isBefore(at)) {
      return;
    }
    _soonAt = at;
    _soon?.cancel();
    _soon = Timer(wait, () async {
      try {
        // your own from your other devices first, or theirs would be
        // answered with nothing
        final missing = [
          for (final p in {_me, ..._people()})
            if (!_all.containsKey(p) && _asked.add(p)) p,
        ];
        if (missing.isNotEmpty) {
          final went = await _post(missing, _ask, {'what': _what});
          _asked.removeAll(missing.where((p) => !went.contains(p)));
          if (went.length < missing.length) _later();
        }
        if (_all.containsKey(_me)) await _spread();
      } catch (_) {
        // no connection: the next change tries again
        _asked.clear();
      }
    });
  }

  DateTime _soonAt = DateTime(0);
  int _tries = 0;

  /// Someone's devices couldn't be found: again after a while, ever longer.
  void _later() {
    if (_tries > 6) return;
    soon(Duration(seconds: 20 << _tries++));
  }

  Future<void> _spread() async {
    if (_going) return soon();
    _going = true;
    try {
      final out = _out(), sign = jsonEncode(out);
      final show = <String>[], hide = <String>[];
      for (final p in {_me, ..._people()}) {
        if (p == _me || mayShow(p)) {
          if (_sent[p] != sign) show.add(p);
        } else if (_sent[p] != 'hidden') {
          hide.add(p);
        }
      }
      if (show.isNotEmpty) {
        final went = await _post(show, _type, out);
        for (final p in went) {
          _sent[p] = sign;
        }
        if (went.length < show.length) _later();
      }
      if (hide.isNotEmpty) {
        final went = await _post(hide, _type, _nothing);
        for (final p in went) {
          _sent[p] = 'hidden';
        }
      }
      if (show.isNotEmpty || hide.isNotEmpty) _changed();
    } finally {
      _going = false;
    }
  }
}
