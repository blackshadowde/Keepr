// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

/// Whether someone is there, as their server tells it.
class CorePresence {
  final bool online;

  /// Signed in, but away from the phone.
  final bool away;

  /// When they were last there.
  final DateTime? seen;
  const CorePresence({this.online = false, this.away = false, this.seen});
}

/// Who's online, for the people on the screen. The new kind of sync doesn't
/// bring it, so it's asked for them only, while there's a connection.
class CoreOnline {
  final Future<CorePresence?> Function(String person) _ask;

  /// Without a connection we can't know.
  final bool Function() _connected;
  final Duration every;
  CoreOnline(
    this._ask,
    this._connected, {
    this.every = const Duration(seconds: 60),
  });

  final _shown = <String, int>{};
  final _known = <String, CorePresence>{};
  final _asked = <String, DateTime>{};
  final _changes = StreamController<void>.broadcast();
  Timer? _again;
  bool _busy = false;

  Stream<void> get changes => _changes.stream;

  /// Offline ourselves, "online" says nothing any more; when they were last
  /// there still does.
  CorePresence? of(String person) {
    final p = _known[person];
    return p == null || _connected() ? p : CorePresence(seen: p.seen);
  }

  /// They're on the screen. [leave] when they aren't any more.
  void show(String person) {
    _shown[person] = (_shown[person] ?? 0) + 1;
    _again ??= Timer.periodic(every, (_) => unawaited(_look()));
    // a whole list comes at once: asked in one go
    scheduleMicrotask(_look);
  }

  void leave(String person) {
    final n = (_shown[person] ?? 0) - 1;
    n > 0 ? _shown[person] = n : _shown.remove(person);
    if (_shown.isEmpty) {
      _again?.cancel();
      _again = null;
    }
  }

  /// The connection came or went.
  void turned() {
    if (_changes.isClosed) return;
    _changes.add(null);
    unawaited(_look());
  }

  Future<void> _look() async {
    if (_busy || _changes.isClosed) return;
    _busy = true;
    try {
      for (;;) {
        if (_changes.isClosed || !_connected()) return;
        final now = DateTime.now();
        // a little early counts, or every other round would pass them by
        final next = _shown.keys.where((p) {
          final at = _asked[p];
          return at == null || now.difference(at) >= every * .9;
        }).firstOrNull;
        if (next == null) return;
        _asked[next] = now;
        final CorePresence? got;
        try {
          got = await _ask(next);
        } catch (_) {
          continue; // no answer: what was known stays
        }
        if (_changes.isClosed) return;
        got == null ? _known.remove(next) : _known[next] = got;
        _changes.add(null);
      }
    } finally {
      _busy = false;
    }
  }

  void close() {
    _again?.cancel();
    _changes.close();
  }
}
