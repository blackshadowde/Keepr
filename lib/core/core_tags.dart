// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';

import 'package:keepr_matrix/matrix_sdk_ffi.dart' as rust;

import 'core_chats.dart';
import 'core_quiet.dart';

/// The short name of one of someone's groups, shown by their name.
class CoreTag {
  final String tag;

  /// The group's picture (mxc://…).
  final String? picture;
  final String? group;
  const CoreTag(this.tag, {this.picture, this.group});

  /// "Wave Lovers" → "WAVE": the first word, letters and digits, 5 at most.
  static String of(String name) => String.fromCharCodes(
    name
        .trim()
        .split(RegExp(r'\s+'))
        .first
        .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '')
        .toUpperCase()
        .runes
        .take(5),
  );

  static CoreTag? _read(Object? j) {
    if (j is! Map) return null;
    final t = j['tag'], a = j['avatar'], r = j['room'];
    if (t is! String || t.isEmpty) return null;
    return CoreTag(
      // whatever they send, it stays a small tag
      String.fromCharCodes(t.runes.take(5)),
      picture: a is String && a.startsWith('mxc://') ? a : null,
      group: r is String ? r : null,
    );
  }

  Map<String, Object?> _json() => {
    'tag': tag,
    'room': ?group,
    'avatar': ?picture,
  };
}

/// Group tags go encrypted to the devices of the people in your encrypted
/// groups, so no server sees which other group you're in. The same as
/// today's Keepr sends, so both understand each other.
class CoreTags implements rust.ToDeviceMessageListener {
  static const _type = 'chat.keepr.tag', _what = 'tag';

  final rust.Client _client;
  final String _me;
  final List<CoreChat> Function() _chats;
  final Future<String?> Function() _load;
  final Future<void> Function(String) _save;

  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  /// Null for someone who said they have none.
  final _all = <String, CoreTag?>{};
  final _sent = <String, String>{};
  final _asked = <String>{};
  final _toAsk = <String>{};
  final _answered = <String, DateTime>{};

  /// Who is in a group, and for how many members that was right.
  final _members = <String, (int, List<String>)>{};
  rust.TaskHandle? _ear;
  Timer? _soon, _keep, _asking;
  bool _closed = false, _going = false;

  CoreTags(
    this._client,
    this._me,
    this._chats, {
    required Future<String?> Function() load,
    required Future<void> Function(String) save,
  }) : _load = load,
       _save = save;

  CoreTag? get mine => _all[_me];

  /// Someone's tag. One that isn't known yet is asked for once.
  CoreTag? of(String person) {
    if (!_closed &&
        !_all.containsKey(person) &&
        person != _me &&
        _asked.add(person)) {
      _toAsk.add(person);
      // everybody on the screen in one go
      _asking ??= Timer(const Duration(seconds: 1), () async {
        _asking = null;
        final who = [..._toAsk];
        _toAsk.clear();
        try {
          final went = await coreQuietPost(_client, who, coreAsk, {
            'what': _what,
          });
          // not found: asked again the next time they show
          _asked.removeAll(who.where((p) => !went.contains(p)));
        } catch (_) {
          _asked.removeAll(who);
        }
      });
    }
    return _all[person];
  }

  /// The groups you can take a tag from.
  List<CoreChat> get groups => [
    for (final c in _chats())
      if (!c.direct && !c.invited && CoreTag.of(c.name).isNotEmpty) c,
  ];

  Future<void> open() async {
    _ear = _client.subscribeToCustomToDeviceMessages(
      eventTypes: const [_type, coreAsk],
      listener: this,
    );
    try {
      final kept = await _load();
      if (kept != null) {
        final j = jsonDecode(kept) as Map<String, Object?>;
        for (final e in (j['all']! as Map<String, Object?>).entries) {
          _all.putIfAbsent(e.key, () => CoreTag._read(e.value));
        }
        _sent.addAll(
          Map<String, String>.from((j['went'] as Map?) ?? const {}),
        );
      }
    } catch (_) {
      // unreadable: people are asked again
    }
    if (!_closed) _changes.add(null);
  }

  void close() {
    _closed = true;
    _soon?.cancel();
    _keep?.cancel();
    _asking?.cancel();
    _ear?.cancel();
    _changes.close();
  }

  void _changed() {
    if (_closed) return;
    _changes.add(null);
    _keep ??= Timer(const Duration(milliseconds: 500), () {
      _keep = null;
      final all = {for (final e in _all.entries) e.key: e.value?._json()};
      unawaited(
        _save(
          jsonEncode({'all': all, 'went': _sent}),
        ).then((_) {}, onError: (_) {}),
      );
    });
  }

  @override
  void onMessage(rust.ToDeviceMessage message) {
    // only what came encrypted
    if (_closed || message.encryptionInfo?.senderId != message.senderId) {
      return;
    }
    unawaited(_heard(message).then((_) {}, onError: (_) {}));
  }

  Future<void> _heard(rust.ToDeviceMessage message) async {
    final from = message.senderId;
    final j = jsonDecode(message.content);
    if (j is! Map<String, Object?>) return;
    final asks = message.eventType == coreAsk;
    if (asks && j['what'] != _what) return;
    // and only from people you're in a group with
    if (from != _me && !await _shares(from)) return;
    if (_closed) return;
    if (!asks) {
      _all[from] = CoreTag._read(j['tag']);
      _changed();
      return;
    }
    // not known here: your other devices answer
    if (!_all.containsKey(_me)) return;
    final last = _answered[from], now = DateTime.now();
    if (last != null && now.difference(last).inSeconds < 60) return;
    _answered[from] = now;
    try {
      await coreQuietPost(_client, [from], _type, {'tag': mine?._json()});
    } catch (_) {
      _answered.remove(from);
    }
  }

  Future<bool> _shares(String who) async {
    if ((await _people()).contains(who)) return true;
    // they may have joined a moment ago: the list hears of it a little later
    await Future<void>.delayed(const Duration(seconds: 3));
    return !_closed && (await _people()).contains(who);
  }

  /// The people in your encrypted groups, at most [most] of each.
  Future<Set<String>> _people({int? most}) async {
    final out = <String>{};
    for (final c in _chats()) {
      if (c.direct || c.invited || !c.encrypted) continue;
      var known = _members[c.id];
      if (known == null || known.$1 != c.members) {
        final list = await _client.getRoom(roomId: c.id)?.members();
        if (list == null) continue;
        known = _members[c.id] = (
          c.members,
          [
            for (final m
                in list.nextChunk(chunkSize: 100000) ??
                    const <rust.RoomMember>[])
              if (m.membership is rust.JoinMembershipState) m.userId,
          ],
        );
        list.dispose();
      }
      out.addAll(most == null ? known.$2 : known.$2.take(most));
    }
    return out..remove(_me);
  }

  /// Shows this group's tag by your name; null for none.
  Future<void> pick(CoreChat? group) async {
    _all[_me] = group == null ? null : _from(group);
    _changed();
    await _spread();
  }

  static CoreTag? _from(CoreChat group) {
    final tag = CoreTag.of(group.name);
    return tag.isEmpty
        ? null
        : CoreTag(tag, picture: group.picture, group: group.id);
  }

  /// A moment later: new people get your tag, and a renamed group's tag
  /// follows. Costs nothing for who never had one.
  void soon([Duration wait = const Duration(seconds: 5)]) {
    if (_closed) return;
    if (!_all.containsKey(_me)) {
      // picked on another of your devices, maybe
      if (_asked.add(_me)) {
        unawaited(
          coreQuietPost(_client, [_me], coreAsk, {
            'what': _what,
          }).then((_) {}, onError: (_) {
            _asked.remove(_me);
          }),
        );
      }
      return;
    }
    if (mine == null && _sent.isEmpty) return;
    _soon ??= Timer(wait, () async {
      _soon = null;
      try {
        final id = mine?.group;
        if (id != null) {
          final now = _chats().where((c) => c.id == id).firstOrNull;
          if (now != null) {
            final next = _from(now);
            if (jsonEncode(next?._json()) != jsonEncode(mine?._json())) {
              _all[_me] = next;
              _changed();
            }
          } else if (_client.getRoom(roomId: id)?.membership() ==
              rust.Membership.left) {
            _all[_me] = null;
            _changed();
          }
        }
        await _spread();
      } catch (_) {
        // no connection: the next change tries again
      }
    });
  }

  Future<void> _spread() async {
    if (_going) return soon();
    _going = true;
    try {
      final content = {'tag': mine?._json()}, sign = jsonEncode(content);
      final to = [
        for (final p in {_me, ...await _people(most: 200)})
          if (_sent[p] != sign) p,
      ];
      for (var i = 0; i < to.length && !_closed; i += 50) {
        final some = to.skip(i).take(50);
        final went = await coreQuietPost(_client, some, _type, content);
        for (final p in went) {
          _sent[p] = sign;
        }
        _changed();
      }
    } finally {
      _going = false;
    }
  }
}
