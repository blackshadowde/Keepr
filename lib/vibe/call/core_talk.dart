// SPDX-License-Identifier: AGPL-3.0-or-later

// One call from start to end: taking a seat in the chat's call, handing the
// keys round, having the other's phone ring, and leaving everything tidy.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:vibe/core/core_calls.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/vibe/call/core_line.dart';

enum CoreTalkStep {
  /// Getting in.
  joining,

  /// You're in, nobody else is yet.
  waiting,
  talking,

  /// It didn't work; [CoreTalk.problem] says why.
  failed,
  over,
}

class CoreTalk extends ChangeNotifier {
  final CoreCalls calls;
  final CoreChat chat;

  /// A video call: starts with the camera on.
  final bool video;
  final CoreLine line;

  /// Lets a group's members join, if you may.
  final Future<void> Function()? letIn;

  /// join, leave or wait (again and again until the next one).
  final void Function(String? sound) sound;
  CoreTalk({
    required this.calls,
    required this.chat,
    required this.video,
    required this.line,
    this.letIn,
    this.sound = _silent,
  }) {
    line.addListener(_moved);
  }
  static void _silent(String? _) {}

  /// How long someone's phone rings before you're told there's no answer.
  static const patience = Duration(seconds: 50);

  CoreTalkStep _step = CoreTalkStep.joining;
  CoreTalkStep get step => _step;

  /// Why it ended or didn't start; null when somebody hung up.
  Object? problem;

  /// When someone else was there first.
  DateTime? since;

  /// Everybody else with a seat.
  List<CoreCallSeat> seats = const [];

  final _heard = <StreamSubscription<Object?>>[];
  Timer? _renew, _quiet, _alone;
  CoreCallRing? _ring;
  List<String> _places = const [];
  bool _sat = false, _met = false;

  bool get _over =>
      _step == CoreTalkStep.over || _step == CoreTalkStep.failed;

  void _go(CoreTalkStep to) {
    if (_over || _step == to) return;
    _step = to;
    notifyListeners();
  }

  Future<void> start() async {
    try {
      final before = await calls.seats(chat.id);
      if (_over) return;
      final others = [
        for (final s in before)
          if (!calls.mine(s)) s,
      ];
      // everybody meets on the server of whoever is there longest
      final places = <String>{
        for (final s in others) ...s.places,
        ...await calls.places(),
      };
      if (places.isEmpty) throw const CoreNoCalls();
      await line.open(group: !chat.direct);
      if (_over) return;
      _heard.add(
        calls.keys
            .where((k) => k.chat == chat.id && k.seat != calls.here)
            .listen((k) => unawaited(line.key(k.key, k.index, k.seat))),
      );

      ({String url, String pass})? way;
      Object? last;
      for (final p in places) {
        try {
          way = await calls.pass(chat.id, [p]);
          _places = [p];
          break;
        } catch (e) {
          last = e;
        }
      }
      if (way == null) throw last ?? const CoreNoCalls();
      if (_over) return;

      if (others.isEmpty && letIn != null) {
        await letIn!().then((_) {}, onError: (_) {});
        if (_over) return;
      }
      _ring = CoreCallRing(
        use: (Uint8List key, int index) =>
            line.key(key, index, calls.here, own: true),
        send: (key, index, to) => calls.share(chat.id, key, index, to),
      );
      _sat = true;
      await calls.sit(chat.id, places: _places, video: video);
      if (_over) {
        // hung up while the seat was being taken
        _sat = true;
        return _stand();
      }
      _renew = Timer.periodic(
        const Duration(hours: 1),
        (_) => unawaited(
          calls
              .sit(chat.id, places: _places, video: video)
              .then((_) {}, onError: (_) {}),
        ),
      );
      await _seated(others);
      _heard.add(
        calls.watch(chat.id).listen(
          (all) => unawaited(
            _seated([
              for (final s in all)
                if (!calls.mine(s)) s,
            ]).then((_) {}, onError: (_) {}),
          ),
        ),
      );
      await line.connect(way.url, way.pass, camera: video);
      if (_over) return;
      if (line.others.isEmpty && others.isEmpty) {
        _go(CoreTalkStep.waiting);
        sound('wait');
        final who = chat.direct ? chat.person : null;
        await calls.ring(chat.id, person: who);
        if (who != null && !_over && !_met) {
          _quiet = Timer(patience, () => _end(const CoreNoAnswer()));
        }
      } else {
        _meet();
      }
      _moved();
    } catch (e) {
      await _fail(e);
    }
  }

  Future<void> _seated(List<CoreCallSeat> others) async {
    if (_over) return;
    seats = others;
    notifyListeners();
    await _ring?.seats(others);
  }

  /// Someone is there.
  void _meet() {
    _quiet?.cancel();
    _alone?.cancel();
    _alone = null;
    if (!_met) {
      _met = true;
      since = DateTime.now();
      sound('join');
    }
    _go(CoreTalkStep.talking);
  }

  int _count = 0;

  void _moved() {
    if (_over) return;
    if (line.lost) {
      unawaited(_end(const CoreCutOff()));
      return;
    }
    if (_step == CoreTalkStep.waiting || _step == CoreTalkStep.talking) {
      final n = line.others.length;
      if (n > 0) {
        if (_met && n != _count) sound(n > _count ? 'join' : 'leave');
        _meet();
      } else if (_met && chat.direct) {
        // they hung up, or their connection broke and may come back
        _alone ??= Timer(const Duration(seconds: 6), () => _end(null));
      } else if (_met && _count > 0) {
        sound('leave');
      }
      _count = n;
    }
    notifyListeners();
  }

  Future<void> hangUp() => _end(null);

  Future<void> _end(Object? why) async {
    if (_over) return;
    problem = why;
    _step = why == null ? CoreTalkStep.over : CoreTalkStep.failed;
    sound(_met || why == null ? 'leave' : null);
    notifyListeners();
    await _stand();
  }

  Future<void> _fail(Object e) async {
    if (_over) return;
    problem = e;
    _step = CoreTalkStep.failed;
    sound(null);
    notifyListeners();
    await _stand();
  }

  /// Gives everything back: the seat, the camera, the microphone.
  Future<void> _stand() async {
    _renew?.cancel();
    _quiet?.cancel();
    _alone?.cancel();
    for (final h in _heard) {
      unawaited(h.cancel());
    }
    _heard.clear();
    final sat = _sat;
    _sat = false;
    await Future.wait([
      line.close().then((_) {}, onError: (_) {}),
      if (sat) _leave(),
    ]);
  }

  /// A seat left behind would show a call nobody is in.
  Future<void> _leave() async {
    for (var i = 0; i < 4; i++) {
      try {
        return await calls.leave(chat.id);
      } catch (_) {
        await Future<void>.delayed(Duration(seconds: 2 << i));
      }
    }
  }

  @override
  void dispose() {
    line.removeListener(_moved);
    if (!_over) {
      _step = CoreTalkStep.over;
      unawaited(_stand());
    }
    super.dispose();
  }
}

/// Your server has no place for calls.
class CoreNoCalls implements Exception {
  const CoreNoCalls();
}

class CoreNoAnswer implements Exception {
  const CoreNoAnswer();
}

/// The connection broke for good.
class CoreCutOff implements Exception {
  const CoreCutOff();
}
