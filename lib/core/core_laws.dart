// SPDX-License-Identifier: AGPL-3.0-or-later

import 'core_account.dart';
import 'core_news.dart';

/// Who may do what in a chat.
class CoreLaws {
  static const type = 'm.room.power_levels';

  /// Above everybody: who made a chat of the newest kind.
  static const owner = 1 << 40;

  final Map<String, Object?> _set;
  final Set<String> _makers;
  final String _me;
  CoreLaws._(this._set, this._makers, this._me);

  static CoreLaws read({
    required List<CoreState> laws,
    required List<CoreState> made,
    required String me,
  }) {
    final m = made.firstOrNull;
    final version = m?.content['room_version'];
    final also = m?.content['additional_creators'];
    // from version 12 on, whoever made it stands above the list
    final above = version is String && (int.tryParse(version) ?? 0) >= 12;
    final set = laws.firstOrNull?.content;
    return CoreLaws._(
      set ??
          {
            // nothing set: only who made it
            if (m != null) 'users': {m.sender: 100},
          },
      above
          ? {
              ?m?.sender,
              if (also is List) ...also.whereType<String>(),
            }
          : const {},
      me,
    );
  }

  /// The same chat with the list [set].
  CoreLaws as(Map<String, Object?> set) => CoreLaws._(set, _makers, _me);

  static int? _int(Object? v) => v is int ? v : null;

  int of(String person) {
    if (_makers.contains(person)) return owner;
    final users = _set['users'];
    return (users is Map ? _int(users[person]) : null) ??
        _int(_set['users_default']) ??
        0;
  }

  int get mine => of(_me);

  CoreRole role(String person) => switch (of(person)) {
    owner => CoreRole.owner,
    >= 100 => CoreRole.admin,
    >= 50 => CoreRole.mod,
    _ => CoreRole.member,
  };

  static const _usual = {
    'ban': 50,
    'kick': 50,
    'redact': 50,
    'invite': 0,
    'events_default': 0,
    'state_default': 50,
    'users_default': 0,
    'notifications/room': 50,
  };

  /// The level something needs: one of the words above, or a kind of
  /// setting ("m.room.name").
  int need(String what) {
    if (what == 'notifications/room') {
      final n = _set['notifications'];
      return (n is Map ? _int(n['room']) : null) ?? 50;
    }
    if (_usual[what] case final usual?) return _int(_set[what]) ?? usual;
    final events = _set['events'];
    return (events is Map ? _int(events[what]) : null) ??
        need('state_default');
  }

  bool may(String what) => mine >= need(what);

  /// A kind of setting that has its own level, not just the usual one.
  bool has(String event) => _map('events').containsKey(event);

  /// Changes to this very list.
  bool get mayChange => may(type);

  /// Someone below you.
  bool above(String person) => person != _me && mine > of(person);

  /// The list with one thing changed. Null when you can't: nothing above
  /// your own level can be given or taken.
  Map<String, Object?>? change(String what, int level) {
    if (!mayChange || need(what) > mine || level > mine) return null;
    if (what == 'notifications/room') {
      return {..._set, 'notifications': {..._map('notifications'), 'room': level}};
    }
    if (_usual.containsKey(what)) return {..._set, what: level};
    return {..._set, 'events': {..._map('events'), what: level}};
  }

  /// The same for someone's role. You can lower your own.
  Map<String, Object?>? raise(String person, int level) {
    if (!mayChange || level > mine || _makers.contains(person)) return null;
    if (person != _me && !above(person)) return null;
    final users = _map('users');
    level == (_int(_set['users_default']) ?? 0)
        ? users.remove(person)
        : users[person] = level;
    return {..._set, 'users': users};
  }

  Map<String, Object?> _map(String key) {
    final v = _set[key];
    return v is Map ? Map<String, Object?>.from(v) : {};
  }
}
