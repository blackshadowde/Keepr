import 'package:flutter_test/flutter_test.dart';
import 'package:vibe/vibe/nearby/vibe_nearby.dart';

// What the Android side sends for Nearby turns into what the screens show.
void main() {
  final raw = {
    'on': true,
    'wanted': true,
    'me': {'id': 'aaaabbbbccccdddd', 'nick': 'quiet-fox'},
    'peers': [
      {'id': '1111222233334444', 'nick': 'sunny-owl', 'keepr': true, 'close': true, 'hops': 0, 'here': true},
      {'id': '5555666677778888', 'nick': 'blue-kite', 'keepr': false, 'close': false, 'hops': 2, 'here': true},
    ],
    'messages': [
      {'id': 'b', 'chat': 'everyone', 'from': '5555666677778888', 'nick': 'blue-kite', 'text': 'gate 4?', 'ts': 2000, 'mine': false, 'unread': true, 'keepr': false, 'hops': 1},
      {'id': 'a', 'chat': 'everyone', 'from': '1111222233334444', 'nick': 'sunny-owl', 'text': 'hi', 'ts': 1000, 'mine': false, 'unread': true, 'keepr': true},
      {'id': 'c', 'chat': '1111222233334444', 'from': 'aaaabbbbccccdddd', 'nick': 'quiet-fox', 'text': 'row 12', 'ts': 3000, 'mine': true, 'status': 'carried', 'carriers': 2},
    ],
    'waiting': [
      {'peer': '1111222233334444', 'nick': 'sunny-owl', 'count': 1, 'carriers': 2},
    ],
    'others': true,
  };

  test('reads the state and sorts messages by time', () {
    final s = NearbyState.from(raw);
    expect(s.on, isTrue);
    expect(s.nick, 'quiet-fox');
    expect(s.messages.map((m) => m.id).toList(), ['a', 'b', 'c']);
    expect(s.unreadIn(NearbyState.everyone), 2);
    expect(s.waiting.single.carriers, 2);
    expect(s.peer('5555666677778888')!.where, '2 phones away');
    expect(s.peer('1111222233334444')!.where, 'Close by');
  });

  test('hides bitchat phones when talking to them is off', () {
    final s = NearbyState.from({...raw, 'others': false});
    expect(s.shownPeers.map((p) => p.nick), ['sunny-owl']);
    expect(s.inChat(NearbyState.everyone).map((m) => m.text), ['hi']);
    expect(s.unreadIn(NearbyState.everyone), 1);
  });

  test('a new message replaces its older copy', () {
    final s = NearbyState.from(raw).withMessage(
      NearbyMessage.from({'id': 'c', 'chat': '1111222233334444', 'from': 'aaaabbbbccccdddd', 'text': 'row 12', 'ts': 3000, 'mine': true, 'status': 'delivered'}),
    );
    expect(s.messages.where((m) => m.id == 'c').single.status, 'delivered');
    expect(s.messages.length, 3);
  });

  test('a person keeps the same colours', () {
    expect(VibeNearby.colours('1111222233334444'), VibeNearby.colours('1111222233334444'));
  });
}
