// What the new engine's notifications say, when they stay away, and what
// their buttons do.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/buddy/bujji_live.dart';
import 'package:vibe/vibe/chat/core_bell.dart';
import 'package:vibe/vibe/chat/core_notices.dart';
import 'package:vibe/vibe/vibe_live_location.dart';
import 'package:vibe/vibe/vibe_send_later.dart';

class _Bell extends CoreBell {
  final shown = <CoreRing>[];
  final cleared = <int>[];
  final waiting = <int>[];
  @override
  Future<void> show(CoreRing r) async => shown.add(r);
  @override
  Future<void> clear(int id, String group) async => cleared.add(id);
  @override
  Future<void> waits(int id, String group, String payload) async =>
      waiting.add(id);
}

class _Chats extends Fake implements CoreChats {
  final heard = StreamController<void>.broadcast(sync: true);
  @override
  List<CoreChat> all;
  _Chats(this.all);
  @override
  Stream<void> get changes => heard.stream;
}

class _Account extends Fake implements CoreAccount {
  final heard = StreamController<CoreNotice>.broadcast(sync: true);
  final read = <String>[];
  ({CoreNotice? notice, bool quiet}) later = (notice: null, quiet: false);
  @override
  final _Chats chats = _Chats([_chat(unread: 0)]);
  @override
  String get id => '@me:x.org';
  @override
  Stream<CoreNotice> get notices => heard.stream;
  @override
  Future<Uint8List> picture(String url, int size) async => Uint8List(3);
  @override
  Future<void> markRead(String chatId) async => read.add(chatId);
  @override
  Future<({CoreNotice? notice, bool quiet})> notice(
    String chat,
    String event,
  ) async => later;
}

CoreChat _chat({required int unread}) => CoreChat(
  id: '!a',
  name: 'Meera',
  direct: true,
  unread: unread,
  person: '@meera:x.org',
);

CoreNotice _note(
  String id, {
  CoreKind kind = CoreKind.text,
  String text = 'Hi',
  DateTime? at,
  CoreNoticeKind what = CoreNoticeKind.message,
}) => CoreNotice(
  kind: what,
  chat: '!a',
  chatName: 'Meera',
  direct: true,
  event: id,
  sender: '@meera:x.org',
  name: 'Meera',
  picture: 'mxc://x/1',
  time: at ?? DateTime.now(),
  words: (kind: kind, text: text),
);

void main() {
  late _Account account;
  late _Bell bell;
  late CoreNotices notices;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init(loadWebConfigFile: false);
    await AppSettings.vibeHideNotificationContent.setItem(false);
  });
  // inside each test: its clock is the test's own
  void begin() {
    account = _Account();
    bell = _Bell();
    notices = CoreNotices(
      account,
      bell: bell,
      patience: const [Duration.zero, Duration.zero],
    );
  }

  void check(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        begin();
        await body(tester);
        notices.close();
      });

  Future<void> tell(WidgetTester tester, CoreNotice n) async {
    account.heard.add(n);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
  }

  void life(WidgetTester tester, AppLifecycleState s) =>
      tester.binding.handleAppLifecycleStateChanged(s);

  NotificationResponse press(String? action, {String? input}) =>
      NotificationResponse(
        notificationResponseType: action == null
            ? NotificationResponseType.selectedNotification
            : NotificationResponseType.selectedNotificationAction,
        actionId: action,
        input: input,
        payload: 'keepr-core|!a|\$1|@me:x.org',
      );

  check('says who wrote what, once each', (tester) async {
    await tell(tester, _note('\$1'));
    await tell(tester, _note('\$1'));
    await tell(tester, _note('\$2', kind: CoreKind.photo, text: 'a.jpg'));
    await tell(tester, _note('\$3', kind: CoreKind.once, text: ''));
    expect(bell.shown.map((r) => r.text), ['Hi', 'Photo', 'View once message']);
    expect(bell.shown.first.name, 'Meera');
    expect(bell.shown.first.chatName, isNull);
    expect(bell.shown.first.picture, isNotNull);
    // the same place each time, so they stack
    expect({for (final r in bell.shown) r.id}, hasLength(1));
  });

  check('not for old ones, nor the chat on the screen', (tester) async {
    await tell(
      tester,
      _note('\$1', at: DateTime.now().subtract(const Duration(hours: 1))),
    );
    expect(bell.shown, isEmpty);
    life(tester, AppLifecycleState.resumed);
    CoreNotices.looking(bell, '!a');
    await tell(tester, _note('\$2'));
    expect(bell.shown, isEmpty);
    // in another chat it peeks in there instead
    CoreNotices.looking(bell, '!b');
    await tell(tester, _note('\$4'));
    expect(bell.shown, isEmpty);
    // the same chat, with the phone put away
    life(tester, AppLifecycleState.inactive);
    await tell(tester, _note('\$3'));
    expect(bell.shown, hasLength(1));
    CoreNotices.gone(bell);
    life(tester, AppLifecycleState.resumed);
  });

  check('keeps quiet about what it says when asked to', (tester) async {
    await AppSettings.vibeHideNotificationContent.setItem(true);
    await tell(tester, _note('\$1'));
    expect(bell.shown.single.hidden, isTrue);
    expect(bell.shown.single.picture, isNull);
  });

  testWidgets('after a restart: what came while Keepr was off', (
    tester,
  ) async {
    final off = DateTime.now().subtract(const Duration(hours: 2));
    await AppSettings.store.setInt(
      'chat.keepr.core_alive',
      off.millisecondsSinceEpoch,
    );
    life(tester, AppLifecycleState.inactive);
    begin();
    final hour = DateTime.now().subtract(const Duration(hours: 1));
    // read on another device meanwhile
    await tell(tester, _note('\$1', at: hour));
    await tester.pump(const Duration(seconds: 3));
    expect(bell.shown, isEmpty);
    account.chats.all = [_chat(unread: 1)];
    await tell(tester, _note('\$2', at: hour));
    await tester.pump(const Duration(seconds: 3));
    expect(bell.shown, hasLength(1));
    // from before that
    await tell(
      tester,
      _note('\$3', at: off.subtract(const Duration(hours: 1))),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(bell.shown, hasLength(1));
    notices.close();
    life(tester, AppLifecycleState.resumed);
  });

  check('waits for a key', (tester) async {
    account.later = (notice: _note('\$1', text: 'Opened'), quiet: false);
    await tell(tester, _note('\$1', kind: CoreKind.locked, text: ''));
    expect(bell.shown.single.text, 'Opened');
    // it was a reaction
    account.later = (notice: null, quiet: true);
    await tell(tester, _note('\$2', kind: CoreKind.locked, text: ''));
    expect(bell.shown, hasLength(1));
    // it never came
    account.later = (notice: null, quiet: false);
    await tell(tester, _note('\$3', kind: CoreKind.locked, text: ''));
    expect(bell.shown.last.text, 'New message');
  });

  check('goes once the chat is read', (tester) async {
    await tell(tester, _note('\$1'));
    // the list hasn't caught up yet: it stays
    account.chats.heard.add(null);
    expect(bell.cleared, isEmpty);
    account.chats
      ..all = [_chat(unread: 1)]
      ..heard.add(null);
    expect(bell.cleared, isEmpty);
    account.chats
      ..all = [_chat(unread: 0)]
      ..heard.add(null);
    expect(bell.cleared, [bell.shown.single.id]);
  });

  check('Bujji tells who shares, and who stopped', (tester) async {
    BujjiLive.sharing.value = const [];
    final BujjiPlace at = (
      id: '!a',
      name: 'Meera',
      direct: true,
      payload: (e) => CoreNotices.payload('@me:x.org', '!a', e),
    );
    final until =
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch;
    BujjiLive.hears(at, '\$l', 'Meera', {
      VibeLive.liveKey: {'until': until},
    }, edit: false);
    expect(BujjiLive.sharing.value.single.name, 'Meera');
    BujjiLive.hears(at, '\$l', 'Meera', {
      VibeLive.liveKey: {'until': until, 'ended': true},
    }, edit: true);
    expect(BujjiLive.sharing.value, isEmpty);
    await tester.pump(const Duration(seconds: 1));
  });

  check('its buttons', (tester) async {
    expect(
      await CoreNotices.answered(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: 'client|!a|\$1',
        ),
        bell: bell,
      ),
      isFalse,
    );
    await CoreNotices.answered(press(CoreNotices.read), bell: bell);
    expect(account.read, ['!a']);
    expect(bell.cleared, hasLength(1));

    // closed: the answer waits for the next time Keepr opens
    notices.close();
    await CoreNotices.answered(
      press(CoreNotices.reply, input: ' On my way '),
      bell: bell,
    );
    expect(bell.waiting, hasLength(1));
    final waiting = VibeSendLater.all().single;
    expect(waiting.text, 'On my way');
    expect(waiting.core, '@me:x.org');

    // tapped before the home is there: it opens as soon as it is
    var started = 0;
    await CoreNotices.answered(press(null), start: () => started++, bell: bell);
    expect(started, 1);
    final opened = <String>[];
    CoreNotices.opener = opened.add;
    expect(opened, ['!a']);
    await CoreNotices.answered(press(null), start: () => started++, bell: bell);
    expect(opened, ['!a', '!a']);
    expect(started, 1);
    CoreNotices.opener = null;
  });
}
