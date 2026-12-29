// The account on the new engine: open once, kept only while it's wanted, and
// never for someone who didn't sign in there. Who writes elsewhere peeks in.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_news.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/core/core_status.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_hold.dart';
import 'package:vibe/vibe/chat/core_peek.dart';
import 'package:vibe/vibe/vibe_peek.dart' show VibePeekTile;

class _Vault extends Fake implements CoreVault {}

class _Statuses extends Fake implements CoreStatuses {
  @override
  // ignore: avoid_setters_without_getters
  set mayShow(bool Function(String person) f) {}
}

class _Chats extends Fake implements CoreChats {
  @override
  List<CoreChat> all;
  _Chats(this.all);
  @override
  Stream<void> get changes => const Stream.empty();
}

class _Account extends Fake implements CoreAccount {
  final done = <String>[];
  final told = StreamController<CoreNotice>.broadcast(sync: true);
  final types = <String, StreamController<bool>>{};
  @override
  bool openly = false;
  @override
  bool strictly = false;
  @override
  final _Chats chats = _Chats([
    const CoreChat(id: '!here', name: 'Leo', direct: true),
    const CoreChat(id: '!a', name: 'Meera', direct: true),
    const CoreChat(id: '!quiet', name: 'Muted', muted: true),
  ]);
  @override
  final _Statuses statuses = _Statuses();
  @override
  CoreSync get sync => CoreSync.online;
  @override
  String get id => '@me:x.org';
  @override
  Stream<CoreNotice> get notices => told.stream;
  @override
  Stream<CoreNews> get news => const Stream.empty();
  @override
  Stream<bool> typing(String chatId) =>
      (types[chatId] = StreamController<bool>(sync: true)).stream;
  @override
  Future<Uint8List> picture(String url, int size) async => throw 'none';
  @override
  void stay() => done.add('stay');
  @override
  Future<void> pause() async => done.add('pause');
  @override
  Future<void> resume() async => done.add('resume');
  @override
  Future<void> close() async => done.add('close');
  @override
  Future<void> signOut() async => done.add('sign out');
}

CoreNotice _note(String chat, String name) => CoreNotice(
  kind: CoreNoticeKind.message,
  chat: chat,
  chatName: name,
  direct: true,
  event: '\$1',
  sender: '@x:x.org',
  name: name,
  time: DateTime.now(),
  words: (kind: CoreKind.text, text: 'Hi'),
);

void main() {
  late _Account account;
  late List<String> opened;
  late bool signedIn;
  late bool direct;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init(loadWebConfigFile: false);
    opened = [];
    signedIn = true;
    direct = true;
    account = _Account();
  });

  CoreHold hold() => CoreHold(
    place: () async => CorePlace(folder: '/none', vault: _Vault()),
    any: (_) async => signedIn,
    reopen: (_) async {
      opened.add('open');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return signedIn ? account : null;
    },
    stays: () => direct,
  );

  testWidgets('starts with Keepr only for who signed in there', (
    tester,
  ) async {
    final h = hold();
    signedIn = false;
    await h.wake();
    expect(opened, isEmpty);
    // signed in, but nothing keeps Keepr running
    signedIn = true;
    direct = false;
    await h.wake();
    expect(opened, isEmpty);
    direct = true;
    unawaited(h.wake());
    await tester.pump(const Duration(milliseconds: 20));
    expect(h.account, account);
    await h.signOut();
    expect(account.done.last, 'sign out');
    expect(h.account, isNull);
  });

  testWidgets('open once, and kept while messages should come', (
    tester,
  ) async {
    final h = hold();
    unawaited(h.wake());
    unawaited(h.enter());
    await tester.pump(const Duration(milliseconds: 20));
    expect(opened, ['open']);
    await h.leave();
    expect(h.account, account);
    expect(account.done, isNot(contains('close')));

    // left with nothing to keep it: it closes with its screens
    unawaited(h.enter());
    await tester.pump();
    direct = false;
    await h.leave();
    expect(h.account, isNull);
    expect(account.done.last, 'close');
  });

  testWidgets('screens closed while it was opening', (tester) async {
    direct = false;
    final h = hold();
    unawaited(h.enter());
    await tester.pump(const Duration(milliseconds: 2));
    unawaited(h.leave());
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(h.account, isNull);
    expect(account.done.last, 'close');
  });

  testWidgets('who writes in another chat peeks in', (tester) async {
    final went = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CorePeekBar(
            account: account,
            chat: '!here',
            onOpen: (c) => went.add(c.id),
          ),
        ),
      ),
    );
    expect(account.types.keys, ['!a']);
    account.types['!a']!.add(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(VibePeekTile), findsOneWidget);
    // their message takes the dots' place
    account.told.add(_note('!a', 'Meera'));
    // this chat and muted ones don't
    account.told
      ..add(_note('!here', 'Leo'))
      ..add(_note('!quiet', 'Muted'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(VibePeekTile), findsOneWidget);
    await tester.tap(find.text('Meera'));
    await tester.pump();
    expect(went, ['!a']);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(VibePeekTile), findsNothing);

    // it goes by itself
    account.told.add(_note('!a', 'Meera'));
    await tester.pump();
    expect(find.byType(VibePeekTile), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pump();
    expect(find.byType(VibePeekTile), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
