// SPDX-License-Identifier: AGPL-3.0-or-later

// Two accounts talk through lib/core/ on a real local server. Runs in the
// "Rust core" workflow; skipped anywhere without that server.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_words.dart';

class _Vault implements CoreVault {
  final kept = <String, String>{};
  @override
  Future<String?> read(String key) async => kept[key];
  @override
  Future<void> write(String key, String value) async => kept[key] = value;
  @override
  Future<void> delete(String key) async => kept.remove(key);
}

Future<T> until<T extends Object>(String what, T? Function() find) async {
  for (var i = 0; i < 300; i++) {
    final v = find();
    if (v != null) return v;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('Waited too long for: $what');
}

void main() {
  final server = Platform.environment['KEEPR_TEST_SERVER'];
  test(
    'two accounts on the new engine',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_core');
      final annaVault = _Vault();
      final benVault = _Vault();
      CorePlace place(String who, CoreVault v, {String? proxy}) =>
          CorePlace(folder: '${folder.path}/$who', vault: v, proxy: proxy);
      Future<CoreAccount> signIn(String who, CoreVault v, [String? pass]) =>
          CoreAccount.signIn(
            place: place(who, v),
            server: server!,
            name: who,
            password: pass ?? 'pass',
            device: 'Keepr test',
          );
      CoreChat? row(CoreAccount a, String id) =>
          a.chats.all.where((c) => c.id == id).firstOrNull;
      CoreMessage? find(CoreMessages m, String text) => m.all
          .where((x) => x.words.text == text && x.send == CoreSend.sent)
          .firstOrNull;

      expect(await CoreAccount.reopen(place('anna', annaVault)), isNull);

      // a wrong password leaves nothing behind
      await expectLater(
        signIn('anna', annaVault, 'wrong'),
        throwsA(
          isA<CoreProblem>().having(
            (p) => p.kind,
            'kind',
            CoreTrouble.wrongPassword,
          ),
        ),
      );
      expect(annaVault.kept, isEmpty);
      final annaFolder = Directory('${folder.path}/anna');
      expect(
        !annaFolder.existsSync() || annaFolder.listSync().isEmpty,
        isTrue,
      );

      // a server that isn't there
      await expectLater(
        CoreAccount.signIn(
          place: place('nobody', _Vault()),
          server: 'http://localhost:1',
          name: 'x',
          password: 'x',
          device: 'x',
        ),
        throwsA(
          isA<CoreProblem>().having(
            (p) => p.kind,
            'kind',
            CoreTrouble.noServer,
          ),
        ),
      );

      final anna = await signIn('anna', annaVault);
      final ben = await signIn('ben', benVault);
      expect(anna.id, '@anna:localhost');
      await anna.chats.ready;

      final id = await anna.newChat(name: 'Core', people: [ben.id]);
      final invite = await until('the invite', () => row(ben, id));
      expect(invite.invited, isTrue);
      expect(invite.name, 'Core');

      final a = await anna.messages(id);
      final b = await ben.messages(id);
      await b.join();
      await until(
        'Ben joined',
        () => row(ben, id)?.invited == false ? true : null,
      );

      await a.send('Hello Ben');
      final got = await until('the message', () => find(b, 'Hello Ben'));
      expect(got.mine, isFalse);
      expect(got.words.kind, CoreKind.text);
      final seen = await until('the row', () {
        final r = row(ben, id);
        return r?.last?.text == 'Hello Ben' ? r : null;
      });
      expect(seen.encrypted, isTrue);
      expect(seen.lastIsMine, isFalse);
      expect(seen.unread, 1);
      await b.read();
      await until('read', () => row(ben, id)?.unread == 0 ? true : null);

      // typed text stays as typed
      await b.send('*not bold* <b> తెలుగు');
      final typed = await until(
        'the answer',
        () => find(a, '*not bold* <b> తెలుగు'),
      );
      expect(typed.sender, ben.id);

      // away and back
      await ben.pause();
      await a.send('While away');
      await ben.resume();
      await until('caught up', () => find(b, 'While away'));

      // older messages load page by page
      for (var i = 0; i < 60; i++) {
        await a.send('n$i');
      }
      await until('all sent', () => find(a, 'n59'));
      await until('all there', () => find(b, 'n59'));

      // opening again without any connection: the chats and messages are there
      a.close();
      b.close();
      await ben.close();
      final again = await CoreAccount.reopen(
        place('ben', benVault, proxy: 'http://127.0.0.1:9'),
      );
      expect(again, isNotNull);
      await again!.chats.ready;
      await until('the row again', () => row(again, id));
      final c = await again.messages(id);
      await until('messages again', () => find(c, 'n59'));

      // written offline: it waits, marked as sending
      await c.send('Later');
      final waiting = await until(
        'the waiting one',
        () => c.all.where((m) => m.words.text == 'Later').firstOrNull,
      );
      expect(waiting.send, CoreSend.sending);
      c.close();
      await again.close();

      // back online: it goes by itself, and older ones load
      final online = (await CoreAccount.reopen(place('ben', benVault)))!;
      final d = await online.messages(id);
      final e = await anna.messages(id);
      await until('sent by itself', () => find(e, 'Later'));
      for (var i = 0; i < 20 && find(d, 'Hello Ben') == null; i++) {
        await d.older();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(find(d, 'Hello Ben'), isNotNull);
      d.close();
      e.close();

      // signing out removes everything
      await online.signOut();
      expect(benVault.kept, isEmpty);
      expect(Directory('${folder.path}/ben').listSync(), isEmpty);
      await anna.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
