// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/core/core_account.dart' show CoreRole;
import 'package:vibe/core/core_calls.dart';
import 'package:vibe/core/core_laws.dart';

void main() {
  final now = DateTime(2026, 12, 29, 12);
  CoreCallSeat seat(String who) => CoreCallSeat(
    person: '@$who:x',
    device: 'D$who',
    until: now.add(const Duration(hours: 1)),
  );

  test('a seat goes out and comes back', () {
    final c = CoreCallSeat.content(
      person: '@a:x',
      device: 'D',
      chat: '!c',
      places: ['https://call.x'],
      video: false,
      now: now,
    );
    CoreCallSeat? read(Map<String, Object?> c, DateTime at) =>
        CoreCallSeat.read(sender: '@a:x', content: c, at: null, now: at);
    final s = read(c, now)!;
    expect(s.id, '@a:x:D');
    expect(s.video, isFalse);
    expect(s.places, ['https://call.x']);
    // gone without saying so
    expect(read(c, now.add(const Duration(hours: 5))), isNull);
    // left
    expect(read(const {}, now), isNull);
    // a place that isn't safe is left out
    final odd = {
      ...c,
      'foci_preferred': [
        {'type': 'livekit', 'livekit_service_url': 'http://call.x'},
      ],
    };
    expect(read(odd, now)!.places, isEmpty);
  });

  test('a key is only taken from the device it is for', () {
    final k = CoreCallKey(
      chat: '!c',
      person: '@a:x',
      device: 'D',
      index: 7,
      key: Uint8List.fromList([1, 2, 3]),
    );
    final c = k.content(now);
    final got = CoreCallKey.read('@a:x', 'D', c)!;
    expect(got.key, [1, 2, 3]);
    expect(got.index, 7);
    expect(got.seat, '@a:x:D');
    expect(CoreCallKey.read('@a:x', 'E', c), isNull);
    expect(
      CoreCallKey.read('@a:x', 'D', {
        ...c,
        'keys': {'index': 300, 'key': 'AQID'},
      }),
      isNull,
    );
  });

  test('a new key when someone leaves, the same for who comes soon', () async {
    var time = now;
    final used = <int>[];
    final sent = <(int, List<String>)>[];
    final keys = <Uint8List>[];
    var fails = false;
    final ring = CoreCallRing(
      now: () => time,
      use: (k, i) async {
        used.add(i);
        keys.add(k);
      },
      send: (k, i, to) async {
        if (fails) throw 'no connection';
        sent.add((i, [for (final s in to) s.person]));
      },
    );
    await ring.seats([]);
    expect(used, [0]);
    expect(sent, isEmpty);
    await ring.seats([seat('b')]);
    await ring.seats([seat('b'), seat('c')]);
    expect(used, [0]);
    expect(sent.map((s) => s.$2), [
      ['@b:x'],
      ['@c:x'],
    ]);
    // nothing changed
    await ring.seats([seat('c'), seat('b')]);
    expect(sent, hasLength(2));
    // later: whoever comes can't hear what was before
    time = time.add(const Duration(minutes: 1));
    await ring.seats([seat('b'), seat('c'), seat('d')]);
    expect(used, [0, 1]);
    expect(sent.last.$2, hasLength(3));
    // someone left: a new one at once
    await ring.seats([seat('c'), seat('d')]);
    expect(used, [0, 1, 2]);
    expect(sent.last.$1, 2);
    expect(sent.last.$2, ['@c:x', '@d:x']);
    expect(keys[0], isNot(keys[1]));
    // who wasn't reached gets it the next time
    fails = true;
    await expectLater(
      ring.seats([seat('c'), seat('d'), seat('e')]),
      throwsA(anything),
    );
    fails = false;
    await ring.seats([seat('c'), seat('d'), seat('e')]);
    expect(sent.last.$1, used.last);
    expect(sent.last.$2, contains('@e:x'));
  });

  group('who may do what', () {
    CoreLaws laws(
      Map<String, Object?>? set, {
      String me = '@me:x',
      String version = '11',
    }) => CoreLaws.read(
      laws: [if (set != null) (key: '', sender: '@o:x', content: set)],
      made: [
        (key: '', sender: '@o:x', content: {'room_version': version}),
      ],
      me: me,
    );
    test('levels', () {
      final l = laws({
        'users': {'@me:x': 50, '@o:x': 100},
        'events': {'m.room.name': 100},
      });
      expect(l.role('@o:x'), CoreRole.admin);
      expect(l.role('@me:x'), CoreRole.mod);
      expect(l.role('@z:x'), CoreRole.member);
      expect(l.may('kick'), isTrue);
      expect(l.may('m.room.name'), isFalse);
      expect(l.may('m.room.topic'), isTrue);
      expect(l.has('m.room.name'), isTrue);
      expect(l.has('m.room.topic'), isFalse);
      expect(l.above('@o:x'), isFalse);
      expect(l.above('@z:x'), isTrue);
      // not above yourself
      expect(l.raise('@z:x', 100), isNull);
      expect(l.change('m.room.name', 0), isNull);
      expect(l.raise('@z:x', 50)!['users'], {
        '@me:x': 50,
        '@o:x': 100,
        '@z:x': 50,
      });
      expect(l.change('m.room.topic', 0)!['events'], {
        'm.room.name': 100,
        'm.room.topic': 0,
      });
      expect(l.change('invite', 50)!['invite'], 50);
    });
    test('who made it stands above everyone from version 12 on', () {
      final l = laws({'users': <String, Object?>{}}, me: '@o:x', version: '12');
      expect(l.role('@o:x'), CoreRole.owner);
      expect(l.mayChange, isTrue);
      expect(l.raise('@o:x', 0), isNull);
      expect(laws(null, me: '@o:x').role('@o:x'), CoreRole.admin);
    });
  });
}
