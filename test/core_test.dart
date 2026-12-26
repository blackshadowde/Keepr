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

  test(
    'home: pins, mutes, archive, spaces, search',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_home');
      Future<CoreAccount> signIn(String who) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$who', vault: _Vault()),
        server: server!,
        name: who,
        password: 'pass',
        device: 'Keepr home test',
      );
      final anna = await signIn('cara');
      final ben = await signIn('dan');
      CoreChat? row(CoreAccount a, String id) =>
          a.chats.all.where((c) => c.id == id).firstOrNull;
      Future<void> becomes(
        String what,
        CoreAccount a,
        String id,
        bool Function(CoreChat c) test,
      ) => until(what, () {
        final c = row(a, id);
        return c != null && test(c) ? true : null;
      });

      // someone by name, and the chat with them is always the same one
      final found = await anna.people('dan');
      expect(found.map((p) => p.id), contains(ben.id));
      expect((await anna.person(ben.id)).id, ben.id);
      final id = await anna.chatWith(ben.id);
      await becomes('the invite', ben, id, (c) => c.invited);
      expect(row(ben, id)!.from, 'cara');
      await ben.accept(id);
      await becomes('in', ben, id, (c) => !c.invited);
      await becomes('direct', anna, id, (c) => c.direct);
      expect(await anna.chatWith(ben.id), id);

      // a quick answer from the list
      await anna.say(id, 'Hi');
      await becomes('unread', ben, id, (c) => c.unread == 1 && c.fresh);
      await ben.markRead(id);
      await becomes('read', ben, id, (c) => !c.fresh);

      await ben.pin(id, true);
      await becomes('pinned', ben, id, (c) => c.pinned);
      await ben.pin(id, false);
      await becomes('unpinned', ben, id, (c) => !c.pinned);
      await ben.mute(id, true);
      await becomes('muted', ben, id, (c) => c.muted);
      await ben.archive(id, true);
      await becomes('archived', ben, id, (c) => c.archived && c.hidden);

      // muted and archived: a new message leaves it there
      await anna.say(id, 'Quiet');
      await becomes('quiet', ben, id, (c) => c.last?.text == 'Quiet');
      expect(row(ben, id)!.hidden, isTrue);

      // not muted: it comes back
      await ben.mute(id, false);
      await becomes('loud', ben, id, (c) => !c.muted);
      await anna.say(id, 'Loud');
      await becomes('back', ben, id, (c) => c.archived && !c.hidden);
      await ben.archive(id, false);
      await becomes('out', ben, id, (c) => !c.archived);

      // a space: its channel lives inside it, and Ben can see and join it
      final space = await anna.newSpace(name: 'Club', people: [ben.id]);
      await until(
        'the space',
        () => anna.spaces.all.where((s) => s.id == space).firstOrNull,
      );
      expect(row(anna, space), isNull);
      expect(await anna.lookInside(space), hasLength(1));
      await until(
        'its channel',
        () => anna.inside.of(space).isNotEmpty ? true : null,
      );
      final general = anna.inside.of(space).single;
      await until(
        'the space invite',
        () => ben.spaces.all
            .where((s) => s.id == space && s.invited)
            .firstOrNull,
      );
      await ben.accept(space);
      final rooms = await ben.lookInside(space);
      expect(rooms.single.id, general);
      expect(rooms.single.name, 'general');
      final second = await anna.newChannel(space, 'second');
      await until(
        'both channels',
        () => anna.inside.of(space).contains(second) ? true : null,
      );
      expect(
        (await ben.lookInside(space)).map((r) => r.id),
        containsAll([general, second]),
      );
      await ben.join(second, const ['localhost']);
      await becomes('in the channel', ben, second, (c) => !c.invited);
      expect(
        (await anna.members(second)).map((p) => p.id),
        containsAll([anna.id, ben.id]),
      );
      await anna.muteSpace(space, true);
      await becomes('muted with its space', anna, second, (c) => c.muted);

      // a public group: found by its name, joined by its address
      final group = await anna.newGroup(name: 'Open house', address: 'open');
      await becomes('public', anna, group, (c) => c.public && !c.encrypted);
      final places = await ben.directory(words: 'Open house');
      final place = await until(
        'the directory',
        () => places.all.where((r) => r.id == group).firstOrNull,
      );
      expect(place.name, 'Open house');
      places.close();
      final joined = await ben.join('#open:localhost');
      expect(joined, (id: group, space: false));
      await becomes('in the group', ben, group, (c) => true);
      await ben.leave(group);
      await until('left', () => row(ben, group) == null ? true : null);

      // more chats than one page
      for (var i = 0; i < 55; i++) {
        await anna.newGroup(name: 'g$i');
      }
      await until(
        'every chat',
        () => anna.chats.all.where((c) => c.name.startsWith('g')).length >= 56
            ? true
            : null,
      );

      await ben.signOut();
      await anna.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'a second device reads everything once unlocked',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_keys');
      Future<CoreAccount> signIn(
        String who,
        String device, {
        bool makeKeys = false,
      }) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$device', vault: _Vault()),
        server: server!,
        name: who,
        password: 'pass',
        device: device,
        makeKeys: makeKeys,
      );
      CoreMessage? find(CoreMessages m, String text) =>
          m.all.where((x) => x.words.text == text).firstOrNull;
      CoreChat? row(CoreAccount a, String id) =>
          a.chats.all.where((c) => c.id == id).firstOrNull;

      final one = await signIn('eve', 'one', makeKeys: true);
      final finn = await signIn('finn', 'finn');
      final id = await one.chatWith(finn.id);
      await until(
        'the invite',
        () => (row(finn, id)?.invited ?? false) ? true : null,
      );
      await finn.accept(id);
      final m1 = await one.messages(id);
      await m1.send('Before');
      final mf = await finn.messages(id);
      await until('Finn reads it', () => find(mf, 'Before'));
      await mf.send('Answer');
      await until('Eve reads it', () => find(m1, 'Answer'));
      final key = await one.keys.create();
      expect(key.length, greaterThan(20));

      final two = await signIn('eve', 'two');
      await until('locked', () => two.keys.locked ? true : null);
      await until('the chat', () => row(two, id));
      final m2 = await two.messages(id);
      await m2.older();
      await until(
        'locked messages',
        () => m2.all.any((x) => x.words.kind == CoreKind.locked) ? true : null,
      );
      expect(find(m2, 'Before'), isNull);

      await expectLater(
        two.keys.unlock('not the key'),
        throwsA(
          isA<CoreProblem>().having(
            (p) => p.kind,
            'kind',
            CoreTrouble.wrongKey,
          ),
        ),
      );
      expect(two.keys.locked, isTrue);

      await two.keys.unlock(key);
      await until('unlocked', () => two.keys.locked ? null : true);
      // in the chat that's already open, and in the list
      await until('an older one', () => find(m2, 'Before'));
      await until('their answer', () => find(m2, 'Answer'));
      await until(
        'the preview',
        () => row(two, id)?.last?.text == 'Answer' ? true : null,
      );
      await mf.send('After');
      await until('a new one', () => find(m2, 'After'));

      m1.close();
      m2.close();
      mf.close();
      await two.signOut();
      await one.signOut();
      await finn.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
