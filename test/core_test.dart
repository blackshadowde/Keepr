// SPDX-License-Identifier: AGPL-3.0-or-later

// Two accounts talk through lib/core/ on a real local server. Runs in the
// "Rust core" workflow; skipped anywhere without that server.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_backup.dart';
import 'package:vibe/core/core_calls.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_confirm.dart';
import 'package:vibe/core/core_keys.dart';
import 'package:vibe/core/core_laws.dart';
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_news.dart';
import 'package:vibe/core/core_notice.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_server.dart';
import 'package:vibe/core/core_sign_up.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_big_files.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_typing.dart' show CoreTypingStyle;
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/vibe_disappearing.dart';
import 'package:vibe/vibe/vibe_live_location.dart' show VibeLive;
import 'package:vibe/vibe/vibe_pq.dart';
import 'package:vibe/vibe/vibe_send_later.dart';
import 'package:vibe/vibe/vibe_typing_style.dart';

/// Nothing that this server asks for.
class _Asks extends CoreSignUpAsks {
  @override
  Future<bool> rules(List<({String name, Uri url})> all) async => false;
  @override
  Future<String?> code({required bool again}) async => null;
  @override
  Future<String?> email() async => null;
  @override
  Future<bool> confirmed(String email, {required bool again}) async => false;
  @override
  Future<bool> page(Uri url, {required bool robot}) async => false;
}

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
      // the name comes a moment after the invite
      await until(
        'its name',
        () => row(ben, id)?.name == 'Core' ? true : null,
      );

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
      anna.strictly = true;
      final id = await anna.chatWith(ben.id);
      // a new key for every message
      final rhythm = await anna.states(id, 'm.room.encryption');
      expect(rhythm.single.content['rotation_period_msgs'], 1);
      expect(await anna.threads(id), isEmpty);
      await becomes('the invite', ben, id, (c) => c.invited);
      await becomes('who invites', ben, id, (c) => c.from == 'cara');
      await ben.accept(id);
      await becomes('in', ben, id, (c) => !c.invited);
      await becomes('direct', anna, id, (c) => c.direct);
      expect(await anna.chatWith(ben.id), id);

      // only people you share a chat with are told you're there
      anna.online.show(ben.id);
      await until(
        'ben being there',
        () => (anna.online.of(ben.id)?.online ?? false) ? true : null,
      );
      anna.online.leave(ben.id);

      // a quick answer from the list
      final told = <CoreNotice>[];
      final ear = ben.notices.listen(told.add);
      await anna.say(id, 'Hi');
      await becomes('unread', ben, id, (c) => c.unread == 1 && c.fresh);
      // and ben is told about it, opened or not
      final note = await until(
        'the notification',
        () => told.where((n) => n.chat == id && n.event != null).firstOrNull,
      );
      expect(note.sender, anna.id);
      expect(note.direct, isTrue);
      // looked up again, it can be read
      for (var i = 0; ; i++) {
        final again = await ben.notice(id, note.event!);
        if (again.notice?.words.text == 'Hi') break;
        if (i == 20) fail('It stays closed: ${again.notice?.words}');
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      const gateway = 'https://push.example.org/_matrix/push/v1/notify';
      await ben.pushTo(
        gateway: gateway,
        key: 'k1',
        app: 'keepr.test',
        device: 'Ben',
      );
      expect(
        await ben.pushers(),
        [(app: 'keepr.test', key: 'k1', gateway: gateway)],
      );
      await ben.pushNoMore(key: 'k1', app: 'keepr.test');
      expect(await ben.pushers(), isEmpty);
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
      told.clear();
      await anna.say(id, 'Quiet');
      await becomes('quiet', ben, id, (c) => c.last?.text == 'Quiet');
      expect(told.where((n) => n.chat == id), isEmpty);
      await ear.cancel();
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
      // one for talking is told apart by everyone, and as private
      final talk = await anna.newChannel(space, 'talk', voice: true);
      final seen = await ben.lookInside(space);
      expect({for (final r in seen) r.id: r.voice}[talk], isTrue);
      expect({for (final r in seen) r.id: r.voice}[second], isFalse);
      expect(await anna.encrypted(talk), isTrue);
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
      final vaults = <String, _Vault>{};
      CorePlace place(String device) => CorePlace(
        folder: '${folder.path}/$device',
        vault: vaults[device] ??= _Vault(),
      );
      Future<CoreAccount> signIn(
        String who,
        String device, {
        bool makeKeys = false,
      }) => CoreAccount.signIn(
        place: place(device),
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

      var two = await signIn('eve', 'two');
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
      m2.close();

      // confirmed now: from the next start its messages can only be read on
      // devices that their owners have confirmed
      expect(two.strict, isFalse);
      expect(two.turnsStrict, isTrue);
      await until(
        'kept as strict',
        () => vaults['two']!.kept.values.any((v) => v.contains('"strict":true'))
            ? true
            : null,
      );
      await two.close();
      two = (await CoreAccount.reopen(place('two')))!;
      expect(two.strict, isTrue);
      await two.chats.ready;
      final m3 = await two.messages(id);
      await m3.send('Strictly');
      await until('her other device reads it', () => find(m1, 'Strictly'));
      await until(
        'his unconfirmed one cannot',
        () => mf.all.any((x) => x.words.kind == CoreKind.locked) ? true : null,
      );
      expect(find(mf, 'Strictly'), isNull);
      m3.close();

      m1.close();
      mf.close();
      await two.signOut();
      await one.signOut();
      await finn.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    "Keepr's own: marks, state, view once, quantum-safe, later, parts",
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      await AppSettings.init(loadWebConfigFile: false);
      final folder = Directory.systemTemp.createTempSync('keepr_own');
      Future<CoreAccount> signIn(String who) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$who', vault: _Vault()),
        server: server!,
        name: who,
        password: 'pass',
        device: 'Keepr own test',
      );
      final ida = await signIn('ida');
      final jon = await signIn('jon');
      CoreChat? row(CoreAccount a, String id) =>
          a.chats.all.where((c) => c.id == id).firstOrNull;
      CoreMessage? find(CoreMessages m, bool Function(CoreMessage m) test) =>
          m.all.where(test).firstOrNull;
      CoreMessage? says(CoreMessages m, String text) =>
          find(m, (x) => x.words.text == text && x.send == CoreSend.sent);

      final id = await ida.chatWith(jon.id);
      await until(
        'the invite',
        () => (row(jon, id)?.invited ?? false) ? true : null,
      );
      await jon.accept(id);
      final idas = await until('hers', () {
        final c = row(ida, id);
        return c != null && c.direct && c.encrypted && c.members == 2
            ? c
            : null;
      });
      final jons = await until('his', () {
        final c = row(jon, id);
        return c != null && !c.invited && c.direct && c.encrypted ? c : null;
      });
      expect(idas.person, jon.id);
      expect(jons.person, ida.id);
      final mi = await ida.messages(id);
      final mj = await jon.messages(id);
      final news = <CoreNews>[];
      jon.news.listen(news.add);

      // a mark is there from the moment it's sent, also on an answer
      var marked = false;
      mi.changes.listen((_) {
        marked |= mi.all.any(
          (x) =>
              x.words.text == 'Party' &&
              x.send == CoreSend.sending &&
              x.extra['chat.keepr.effect'] == 'party',
        );
      });
      const party = CoreWriting(extra: {'chat.keepr.effect': 'party'});
      await mi.send('Party', how: party);
      final got = await until('the effect', () => says(mj, 'Party'));
      expect(got.extra['chat.keepr.effect'], 'party');
      expect(marked, isTrue);
      await mj.send('Yes!', how: party, to: got);
      final yes = await until('the answer', () => says(mi, 'Yes!'));
      expect(yes.extra['chat.keepr.effect'], 'party');
      expect(yes.reply?.id, got.id);
      expect(
        news.any(
          (n) =>
              n.kind == CoreNewsKind.message &&
              !n.mine &&
              n.chat == id &&
              n.content['body'] == 'Party',
        ),
        isTrue,
      );

      // how long messages stay reaches the other side, from the list alone
      await ida.setState(
        id,
        VibeDisappearing.type,
        VibeDisappearing.content(const Duration(hours: 1)),
      );
      for (var i = 0; ; i++) {
        final t = await CoreUpkeep.disappearing(jon, id);
        if (t?.duration == const Duration(hours: 1)) break;
        expect(i, lessThan(100), reason: 'the timer never came');
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      // opened once: her app deletes it
      final up = CoreUpkeep(ida);
      await mi.send(
        'Secret',
        how: const CoreWriting(extra: {CoreMessage.onceKey: true}),
      );
      final once = await until(
        'view once',
        () => find(mj, (x) => x.words.kind == CoreKind.once),
      );
      await mj.viewed(once);
      await until(
        'deleted',
        () => find(
          mj,
          (x) => x.id == once.id && x.words.kind == CoreKind.deleted,
        ),
      );

      // later: it waits for its time, then goes by itself
      await VibeSendLater.add(
        id,
        'Not yet',
        DateTime.now().add(const Duration(hours: 1)),
        core: ida.id,
      );
      await VibeSendLater.add(
        id,
        'Now',
        DateTime.now().subtract(const Duration(seconds: 1)),
        core: ida.id,
      );
      await up.sendDue();
      await until('the one that was due', () => says(mj, 'Now'));
      expect(VibeSendLater.forRoom(id).single.text, 'Not yet');
      up.close();

      // servers refuse a state key that begins with a person's id: why the
      // quantum-safe keys never got through before
      await expectLater(
        ida.setState(id, VibePq.keyType, {
          'v': 1,
        }, key: '${ida.id}|${ida.device}'),
        throwsA(isA<CoreProblem>()),
      );

      // quantum-safe: not before both devices have shared a key
      expect(await CorePq.on(ida, idas), isFalse);
      await CorePq.publish(ida, idas);
      expect(await CorePq.on(ida, idas), isFalse);
      await CorePq.publish(jon, jons);
      for (final (who, chat) in [(ida, idas), (jon, jons)]) {
        for (var i = 0; !await CorePq.on(who, chat); i++) {
          expect(
            i,
            lessThan(100),
            reason: 'still off: ${await CorePq.missing(who, chat)}',
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      mi.opener = CorePq.opener(ida, idas);
      await CorePq.send(
        ida,
        idas,
        mi,
        'Sealed words',
        how: const CoreWriting(html: 'Sealed <b>words</b>'),
      );
      final raw = await until('it arrives', () => says(mj, VibePq.fallback));
      expect(raw.sealed, isFalse);
      expect(
        jsonEncode(await jon.look(id, raw.id!)),
        isNot(contains('Sealed words')),
      );
      // his phone has only its own key: the chat key comes from the share
      VibePq.forget();
      const store = FlutterSecureStorage();
      for (final k in (await store.readAll()).keys.toList()) {
        if (k.startsWith('keepr_pq_s_')) await store.delete(key: k);
      }
      mj.opener = CorePq.opener(jon, jons);
      VibePq.changed.addListener(mj.refresh);
      final open = await until('opened', () => says(mj, 'Sealed words'));
      expect(open.sealed, isTrue);
      expect(open.html, contains('<b>words</b>'));
      // an answer to it, then changed
      await CorePq.send(jon, jons, mj, 'Me too', to: open);
      final me = await until('the sealed answer', () => says(mi, 'Me too'));
      expect(me.sealed, isTrue);
      expect(me.reply?.id, open.id);
      expect(me.reply?.words?.text, 'Sealed words');
      final mine = await until('his own', () => says(mj, 'Me too'));
      await CorePq.edit(jon, jons, mj, mine, 'Me three');
      final three = await until('the change', () => says(mi, 'Me three'));
      expect(three.sealed, isTrue);
      expect(three.id, me.id);
      VibePq.changed.removeListener(mj.refresh);

      // a key that someone else signed doesn't count
      await jon.setState(
        id,
        VibePq.keyType,
        {
          ...await jon.signed(
            VibePq.keyContent(jon.id, 'OTHER', base64Encode(Uint8List(1184))),
          ),
        },
        key: VibePq.stateKey(jon.id, 'OTHER'),
      );
      expect(await CorePq.on(jon, jons), isTrue);

      // a live place: sent, moved, ended without a connection to wait for
      Map<String, Object?> live(int ts, {bool ended = false}) => {
        'msgtype': 'm.location',
        'body': 'Live',
        'geo_uri': 'geo:52.$ts,13.4',
        VibeLive.liveKey: {'until': 9999999999999, 'ended': ended, 'ts': ts},
      };
      Map<String, Object?> change(String of, Map<String, Object?> c) => {
        ...c,
        'body': '* Live',
        'm.new_content': c,
        'm.relates_to': {'rel_type': 'm.replace', 'event_id': of},
      };
      final there = CoreUpkeep.live(ida, idas);
      final spot = (await there.send(live(1)))!;
      int? ts(CoreMessage? m) => (m?.extra[VibeLive.liveKey] as Map?)?['ts'] as int?;
      await until(
        'the place',
        () => find(mj, (x) => x.id == spot && ts(x) == 1),
      );
      await there.send(change(spot, live(2)));
      final moved = await until(
        'moved',
        () => find(mj, (x) => x.id == spot && ts(x) == 2),
      );
      expect(moved.place, 'geo:52.2,13.4');
      await there.keep(change(spot, live(3, ended: true)));
      await until('ended', () => find(mj, (x) => x.id == spot && ts(x) == 3));

      // her own typing indicator reaches him, and only counts from her
      final his = jon.open(id);
      his.states(VibeTypingStyle.type);
      await VibeTypingStyle.keep(
        const VibeTypingStyle(emojis: ['☕'], text: 'is on it…'),
      );
      await CoreTypingStyle.share(ida, row(ida, id)!);
      final style = await until(
        'her typing indicator',
        () => CoreTypingStyle.of(his, ida.id),
      );
      expect(style.text, 'is on it…');
      expect(CoreTypingStyle.of(his, jon.id), isNull);
      await VibeTypingStyle.keep(const VibeTypingStyle());
      await CoreTypingStyle.share(ida, row(ida, id)!);
      await until(
        'the usual dots again',
        () => CoreTypingStyle.of(his, ida.id) == null ? true : null,
      );
      his.close();

      // words sent as a sticker: a picture without a frame
      final dot = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
        '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      await mi.sendFile(
        CoreOutgoing(
          name: 'Good job.png',
          mime: 'image/png',
          size: dot.length,
          bytes: dot,
          width: 1,
          height: 1,
          sticker: true,
        ),
      );
      final sticker = await until(
        'the sticker',
        () => find(mj, (x) => x.words.kind == CoreKind.sticker),
      );
      expect(sticker.caption, isEmpty);
      expect(await jon.media(sticker.media!), dot);
      // as it goes to the gallery: from what came in
      final heard = await until(
        'the news of it',
        () => news
            .where((n) => n.content['chat.keepr.sticker'] == true)
            .firstOrNull,
      );
      expect(await jon.fileOf(heard.content), dot);
      // sent on, it's still that picture
      expect(await mj.forward(sticker), isTrue);
      final on = await until(
        'the sticker again',
        () => find(mi, (x) => !x.mine && x.media?.name == 'Good job.png'),
      );
      expect(await ida.media(on.media!), dot);

      // a file in parts
      final big = Uint8List.fromList(
        List.generate(2500, (i) => (i * 31 + i ~/ 7) % 256),
      );
      await CoreBigFiles.send(
        ida,
        id,
        CoreOutgoing(
          name: 'big.bin',
          mime: 'application/octet-stream',
          size: big.length,
          bytes: big,
        ),
        1250,
      );
      final last = await until(
        'the last part',
        () => find(mj, (x) => CoreBigFiles.info(x)?['index'] == 2),
      );
      final parts = CoreBigFiles.info(last)!['parts']! as List;
      expect(parts, hasLength(2));
      final card = CoreBigFiles.card(jon, id, last);
      final whole = <int>[];
      for (final p in [...parts.cast<String>(), last.id!]) {
        whole.addAll((await card.part(p))!.bytes);
      }
      expect(whole, big);

      mi.close();
      mj.close();
      await ida.signOut();
      await jon.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'devices: confirm, rename, sign out, new password',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_devices');
      Future<CoreAccount> signIn(String at, String pass, {bool keys = false}) =>
          CoreAccount.signIn(
            place: CorePlace(folder: '${folder.path}/$at', vault: _Vault()),
            server: server!,
            name: 'kim',
            password: pass,
            device: at,
            makeKeys: keys,
          );
      Matcher trouble(CoreTrouble t) =>
          throwsA(isA<CoreProblem>().having((p) => p.kind, 'kind', t));
      final phone = await signIn('Phone', 'pass', keys: true);
      await until('its keys', () => phone.keys.confirmed ? true : null);
      final pad = await signIn('Tablet', 'pass');
      expect(pad.keys.confirmed, isFalse);

      Future<void> ready(CoreAccount a) async {
        for (var i = 0; ; i++) {
          try {
            await a.confirm.listen();
            return;
          } catch (_) {
            if (i > 100) rethrow;
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
        }
      }

      await ready(phone);
      await ready(pad);

      // called off by the one that was asked
      await pad.confirm.ask();
      await until(
        'the question',
        () => phone.confirm.step == CoreConfirmStep.asked ? true : null,
      );
      expect(phone.confirm.own, isTrue);
      await phone.confirm.stop();
      await until(
        'called off',
        () => pad.confirm.step == CoreConfirmStep.failed ? true : null,
      );

      // and once properly
      await pad.confirm.ask();
      await until(
        'asked again',
        () => phone.confirm.step == CoreConfirmStep.asked ? true : null,
      );
      expect(phone.confirm.device, 'Tablet');
      await phone.confirm.accept();
      for (final a in [phone, pad]) {
        await until(
          'the pictures',
          () => a.confirm.step == CoreConfirmStep.compare ? true : null,
        );
        expect(a.confirm.pictures, hasLength(7));
      }
      expect(phone.confirm.pictures, pad.confirm.pictures);
      await phone.confirm.same();
      await pad.confirm.same();
      for (final a in [phone, pad]) {
        await until(
          'both sure',
          () => a.confirm.step == CoreConfirmStep.done ? true : null,
        );
      }
      await until('confirmed', () => pad.keys.confirmed ? true : null);

      // where it's signed in
      final all = await phone.signIns();
      // making the account may have left one of its own behind
      final some = all.length;
      CoreSignIn its(List<CoreSignIn> l) =>
          l.singleWhere((d) => d.id == pad.device);
      expect(all.first.here, isTrue);
      expect(all.first.confirmed, isTrue);
      expect(its(all).name, 'Tablet');
      expect(its(all).confirmed, isTrue);
      await phone.renameSignIn(pad.device, 'Big one');
      expect(its(await phone.signIns()).name, 'Big one');

      // another password, on this device only
      await expectLater(
        phone.changePassword(now: 'no', next: 'new one', signOutOthers: false),
        trouble(CoreTrouble.wrongPassword),
      );
      await phone.changePassword(
        now: 'pass',
        next: 'new one',
        signOutOthers: false,
      );
      expect(await phone.signIns(), hasLength(some));
      await expectLater(
        signIn('Third', 'pass'),
        trouble(CoreTrouble.wrongPassword),
      );

      // the other one is signed out from here
      await expectLater(
        phone.endSignIns([pad.device]),
        trouble(CoreTrouble.needsPassword),
      );
      await expectLater(
        phone.endSignIns([pad.device], password: 'pass'),
        trouble(CoreTrouble.wrongPassword),
      );
      await phone.endSignIns([pad.device], password: 'new one');
      expect(
        (await phone.signIns()).where((d) => d.id == pad.device),
        isEmpty,
      );

      await pad.close();
      await phone.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'what notifies, blocked people, emails, closing the account',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_end');
      Future<CoreAccount> signIn(String at) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$at', vault: _Vault()),
        server: server!,
        name: 'rosa',
        password: 'pass',
        device: at,
        makeKeys: at == 'One',
      );
      Matcher trouble(CoreTrouble t) =>
          throwsA(isA<CoreProblem>().having((p) => p.kind, 'kind', t));
      final me = await signIn('One');
      await until('its keys', () => me.keys.confirmed ? true : null);

      Future<CoreRule> rule(String id) async =>
          (await me.rules()).firstWhere((r) => r.id == id);
      const one = '.m.rule.room_one_to_one';
      expect((await rule(one)).on, isTrue);
      expect((await rule('.m.rule.master')).on, isFalse);
      await me.setRules([await rule(one)], false);
      expect((await rule(one)).on, isFalse);
      await me.setRules([await rule(one)], true);
      expect((await rule(one)).on, isTrue);

      // a muted chat has a rule of its own, and can lose it
      final chat = await me.newGroup(name: 'Quiet');
      await until(
        'the group',
        () => me.chats.all.where((c) => c.id == chat).firstOrNull,
      );
      await me.mute(chat, true);
      final own = (await me.rules()).singleWhere((r) => r.own);
      expect(own.id, chat);
      expect(own.quiet, isTrue);
      await me.dropRule(own);
      await me.dropRule(own);
      expect((await me.rules()).where((r) => r.own), isEmpty);

      expect(await me.blocked(), isEmpty);
      await me.block('@anna:localhost', true);
      expect(await me.blocked(), {'@anna:localhost'});
      await me.block('@anna:localhost', false);
      expect(await me.blocked(), isEmpty);

      expect(await me.addresses(), isEmpty);
      final keys = await me.publicKeys();
      expect(keys.account, isNotNull);
      expect(keys.device, isNotNull);

      await expectLater(me.end(), trouble(CoreTrouble.needsPassword));
      await expectLater(
        me.end(password: 'no'),
        trouble(CoreTrouble.wrongPassword),
      );
      await me.end(password: 'pass');
      // this phone is cleaned up although the server knows it no more
      await me.signOut();
      await expectLater(signIn('Two'), throwsA(isA<CoreProblem>()));
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a new account, a code for another device, a key file',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_new');
      CorePlace place(String at) =>
          CorePlace(folder: '${folder.path}/$at', vault: _Vault());
      final way = await CoreAccount.reach(place('look'), server!);
      expect(way.password, isTrue);
      final up = CoreSignUp(way.address);
      Matcher trouble(CoreTrouble t) =>
          throwsA(isA<CoreProblem>().having((p) => p.kind, 'kind', t));
      await expectLater(up.free('anna'), trouble(CoreTrouble.nameTaken));
      await up.free('quin');
      final asks = _Asks();
      await up.make(name: 'quin', password: 'a long pass 7', asks: asks);
      await expectLater(
        up.make(name: 'quin', password: 'a long pass 7', asks: asks),
        trouble(CoreTrouble.nameTaken),
      );
      final one = await CoreAccount.signIn(
        place: place('one'),
        server: server,
        name: 'quin',
        password: 'a long pass 7',
        device: 'One',
        makeKeys: true,
      );
      await until('its keys', () => one.keys.confirmed ? true : null);

      // something to read
      final chat = await one.newGroup(name: 'Notes', people: const []);
      await one.say(chat, 'a line to keep');
      final said = await one.messages(chat);
      await until(
        'sent',
        () => said.all.any(
              (m) =>
                  m.words.text == 'a line to keep' &&
                  (m.id?.startsWith(r'$') ?? false),
            )
            ? true
            : null,
      );
      said.close();
      final file = '${folder.path}/keys.txt';
      await one.keys.save(file, 'open sesame');
      expect(File(file).readAsStringSync(), contains('MEGOLM SESSION DATA'));

      // the other device, with a code instead of the password
      await expectLater(one.loginCode(), trouble(CoreTrouble.needsPassword));
      final code = await one.loginCode(password: 'a long pass 7');
      expect(code.time.inSeconds, greaterThan(10));
      final two = await CoreAccount.signInWithCode(
        place: place('two'),
        server: code.link.queryParameters['hs']!,
        code: code.link.queryParameters['token']!,
        device: 'Two',
      );
      expect(two.id, one.id);
      expect(two.device, isNot(one.device));
      // once only
      await expectLater(
        CoreAccount.signInWithCode(
          place: place('three'),
          server: server,
          code: code.link.queryParameters['token']!,
          device: 'Three',
        ),
        throwsA(isA<CoreProblem>()),
      );
      await expectLater(
        two.keys.read(file, 'wrong'),
        trouble(CoreTrouble.badFile),
      );
      expect(await two.keys.read(file, 'open sesame'), greaterThan(0));
      await until(
        'readable there',
        () => two.chats.all.any(
              (c) => c.id == chat && c.last?.text == 'a line to keep',
            )
            ? true
            : null,
      );
      await two.signOut();
      await one.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test('the next step of making an account', () {
    const email = {
      'stages': ['m.login.recaptcha', 'm.login.email.identity'],
    };
    const code = {
      'stages': ['m.login.registration_token', 'm.login.dummy'],
    };
    // the way without web pages first
    expect(
      CoreSignUp.next([email, code], null),
      'm.login.registration_token',
    );
    expect(
      CoreSignUp.next([email, code], ['m.login.registration_token']),
      'm.login.dummy',
    );
    expect(
      CoreSignUp.next([email], ['m.login.recaptcha']),
      'm.login.email.identity',
    );
    expect(CoreSignUp.next([], null), isNull);
  });

  test(
    'the recovery key: a new one, and starting over',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_recovery');
      Future<CoreAccount> signIn(String at, {bool keys = false}) =>
          CoreAccount.signIn(
            place: CorePlace(folder: '${folder.path}/$at', vault: _Vault()),
            server: server!,
            name: 'pia',
            password: 'pass',
            device: at,
            makeKeys: keys,
          );
      Matcher trouble(CoreTrouble t) =>
          throwsA(isA<CoreProblem>().having((p) => p.kind, 'kind', t));
      final one = await signIn('one', keys: true);
      await until(
        'nothing made yet',
        () => one.keys.recovery == CoreRecovery.none ? true : null,
      );
      final first = await one.keys.create();
      await until(
        'made',
        () => one.keys.recovery == CoreRecovery.ready ? true : null,
      );
      final second = await one.keys.change();
      expect(second, isNot(first));

      final two = await signIn('two');
      await until(
        'locked',
        () => two.keys.recovery == CoreRecovery.locked ? true : null,
      );
      await expectLater(
        two.keys.unlock(first),
        trouble(CoreTrouble.wrongKey),
      );
      await two.keys.unlock(second);
      await until('unlocked', () => two.keys.confirmed ? true : null);

      // lost: from a device that never had it
      final three = await signIn('three');
      await until('locked too', () => three.keys.locked ? true : null);
      String third;
      try {
        third = await three.keys.startOver();
      } on CoreProblem catch (e) {
        expect(e.kind, CoreTrouble.needsPassword);
        await expectLater(
          three.keys.startOver(password: 'no'),
          trouble(CoreTrouble.wrongPassword),
        );
        // nothing happened yet
        expect(three.keys.locked, isTrue);
        third = await three.keys.startOver(password: 'pass');
      }
      expect(third, isNot(second));
      await until('its own keys', () => three.keys.confirmed ? true : null);
      expect(three.keys.recovery, CoreRecovery.ready);

      final four = await signIn('four');
      await until('locked again', () => four.keys.locked ? true : null);
      await expectLater(
        four.keys.unlock(second),
        trouble(CoreTrouble.wrongKey),
      );
      await four.keys.unlock(third);
      await until('the new one works', () => four.keys.confirmed ? true : null);
      for (final a in [one, two, three, four]) {
        await a.signOut();
      }
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'two people make sure of each other',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_people');
      Future<CoreAccount> signIn(String who) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$who', vault: _Vault()),
        server: server!,
        name: who,
        password: 'pass',
        device: 'Test $who',
        makeKeys: true,
      );
      final oli = await signIn('oli');
      final nia = await signIn('nia');
      for (final a in [oli, nia]) {
        await until('its keys', () => a.keys.confirmed ? true : null);
        for (var i = 0; ; i++) {
          try {
            await a.confirm.listen();
            break;
          } catch (_) {
            if (i > 100) rethrow;
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
        }
      }
      final chat = await oli.chatWith(nia.id);
      await until(
        'the invite',
        () => nia.chats.all.any((c) => c.id == chat) ? true : null,
      );
      await nia.accept(chat);
      await until(
        'both in it',
        () => oli.chats.all.any((c) => c.id == chat && c.members == 2)
            ? true
            : null,
      );
      expect((await oli.trust(nia.id)).confirmed, isFalse);
      expect(await oli.strangers(chat), isEmpty);

      await oli.confirm.askPerson(nia.id);
      await until(
        'the question',
        () => nia.confirm.step == CoreConfirmStep.asked ? true : null,
      );
      expect(nia.confirm.own, isFalse);
      expect(nia.confirm.person, oli.id);
      await nia.confirm.accept();
      for (final a in [oli, nia]) {
        await until(
          'the pictures',
          () => a.confirm.step == CoreConfirmStep.compare ? true : null,
        );
      }
      expect(oli.confirm.pictures, hasLength(7));
      expect(oli.confirm.pictures, nia.confirm.pictures);
      await oli.confirm.same();
      await nia.confirm.same();
      for (final a in [oli, nia]) {
        await until(
          'both sure',
          () => a.confirm.step == CoreConfirmStep.done ? true : null,
        );
      }
      // at once, and a little later the server says so too
      expect((await oli.trust(nia.id)).confirmed, isTrue);
      oli.confirm.fresh.clear();
      final clock = Stopwatch()..start();
      while (!(await oli.trust(nia.id)).confirmed) {
        expect(clock.elapsed.inSeconds, lessThan(75), reason: 'never confirmed');
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      // ignore: avoid_print
      print('confirmed by the server after ${clock.elapsed.inSeconds} s');

      // what the comparing left in the chat
      final all = await oli.messages(chat);
      await Future<void>.delayed(const Duration(seconds: 2));
      for (final m in all.all) {
        // ignore: avoid_print
        print('in the chat: ${m.words.kind} ${m.note} ${m.words.text}');
      }
      expect(all.all.where((m) => m.words.kind == CoreKind.text), isEmpty);
      all.close();

      // a sign-in nobody confirmed
      final odd = await CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/odd', vault: _Vault()),
        server: server!,
        name: 'nia',
        password: 'pass',
        device: 'Unknown',
      );
      for (var i = 0; (await oli.strangers(chat)).isEmpty; i++) {
        expect(i, lessThan(100), reason: 'the new device was never seen');
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      expect((await oli.trust(nia.id)).unsure, 1);
      await odd.signOut();
      await oli.signOut();
      await nia.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'a call: seats, keys, a ring; who may do what in a group',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_calls');
      Future<CoreAccount> signIn(String who) => CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/$who', vault: _Vault()),
        server: server!,
        name: who,
        password: 'pass',
        device: 'Test $who',
        makeKeys: true,
      );
      final uma = await signIn('uma');
      final vic = await signIn('vic');
      Future<void> soon(String what, Future<bool> Function() is_) async {
        for (var i = 0; i < 100; i++) {
          if (await is_()) return;
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        fail('Waited too long for: $what');
      }

      Future<void> both(String chat) async {
        await until(
          'the invite',
          () => vic.chats.all.any((c) => c.id == chat && c.invited)
              ? true
              : null,
        );
        await vic.accept(chat);
        await soon(
          'both in',
          () async =>
              (await uma.members(chat)).length == 2 &&
              (await vic.members(chat)).length == 2,
        );
      }

      final chat = await uma.chatWith(vic.id);
      await both(chat);
      final heard = <CoreCallKey>[];
      final ear = vic.calls.keys.listen(heard.add);
      expect(await uma.calls.seats(chat), isEmpty);
      await uma.calls.sit(
        chat,
        places: ['https://call.example.org'],
        video: false,
      );
      await vic.calls.sit(chat, places: const [], video: true);
      for (final a in [uma, vic]) {
        await soon(
          'both seats',
          () async => (await a.calls.seats(chat)).length == 2,
        );
      }
      final seats = await vic.calls.seats(chat);
      final hers = seats.firstWhere((s) => !vic.calls.mine(s));
      expect(hers.person, uma.id);
      expect(hers.video, isFalse);
      expect(hers.places, ['https://call.example.org']);

      final key = Uint8List.fromList(List.generate(16, (i) => i));
      // a device that isn't known yet gets nothing: asked for by a message
      await uma.post(chat, {'msgtype': 'm.text', 'body': 'Can you hear me?'});
      await soon('the key', () async {
        await uma.calls.share(chat, key, 3, [
          for (final s in await uma.calls.seats(chat))
            if (!uma.calls.mine(s)) s,
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        return heard.isNotEmpty;
      });
      expect(heard.first.key, key);
      expect(heard.first.index, 3);
      expect(heard.first.chat, chat);
      expect(heard.first.seat, hers.id);

      await uma.calls.ring(chat, person: vic.id);
      await uma.calls.leave(chat);
      await soon(
        'one seat',
        () async => (await vic.calls.seats(chat)).length == 1,
      );
      await vic.calls.leave(chat);
      await ear.cancel();

      // who may do what
      final group = await uma.newGroup(name: 'Garden', people: [vic.id]);
      await both(group);
      var hersNow = await uma.laws(group);
      var his = await vic.laws(group);
      expect(his.role(vic.id), CoreRole.member);
      expect(his.may('m.room.name'), isFalse);
      // members may join a call once someone who can allows it
      expect(his.may(CoreCallSeat.type), isFalse);
      await uma.openCalls(group);
      await soon(
        'calls are open',
        () async => (await vic.laws(group)).may(CoreCallSeat.type),
      );
      await vic.calls.sit(group, places: const [], video: true);
      await vic.calls.leave(group);
      // a group's stickers, and your own
      final dot = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      final url = await uma.upload(dot, 'image/png');
      expect(await vic.whole(url), dot);
      final pack = const CorePack({}).rename('Garden').add([
        (
          code: 'leaf',
          url: url,
          mime: 'image/png',
          bytes: dot.length,
          width: 1,
          height: 1,
          uses: ['sticker'],
          from: null,
        ),
      ]);
      await uma.setState(group, CorePack.groupType, pack.json, key: 'garden');
      await soon('the pack', () async {
        final all = await vic.packs(group);
        return all['garden']?.pack.has('leaf') ?? false;
      });
      // under its newer name, as other apps may keep it
      await uma.setState(
        group,
        CorePack.newGroupType,
        pack.rename('Newer').json,
        key: 'newer',
      );
      await soon(
        'the newer pack',
        () async => (await vic.packs(group))['newer']?.pack.name == 'Newer',
      );
      await vic.keep(CorePack.mineType, pack.json);
      await soon(
        'his own',
        () async => CorePack(
          await vic.kept(CorePack.mineType) ?? const {},
        ).has('leaf'),
      );
      hersNow = await uma.laws(group);
      expect(hersNow.above(vic.id), isTrue);
      await uma.setState(group, CoreLaws.type, hersNow.raise(vic.id, 50)!);
      await soon('a moderator', () async {
        his = await vic.laws(group);
        return his.role(vic.id) == CoreRole.mod;
      });
      expect(his.may('kick'), isTrue);
      expect(his.raise(uma.id, 0), isNull);
      hersNow = await uma.laws(group);
      await uma.setState(group, CoreLaws.type, hersNow.change('invite', 100)!);
      await soon(
        'the change',
        () async => !(await vic.laws(group)).may('invite'),
      );
      await uma.setChatPicture(
        group,
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
        ),
        type: 'image/png',
      );
      await until(
        'the picture',
        () => vic.chats.all.any((c) => c.id == group && c.picture != null)
            ? true
            : null,
      );
      await uma.renameChat(group, 'Kitchen garden');
      await until(
        'the name',
        () => vic.chats.all.any((c) => c.name == 'Kitchen garden')
            ? true
            : null,
      );
      await uma.openUp(group, 'kitchen');
      await soon(
        'the address',
        () async => uma.address(group)?.startsWith('#kitchen:') ?? false,
      );
      await uma.closeUp(group);
      await uma.removePerson(group, vic.id, ban: true);
      await soon(
        'banned',
        () async => (await uma.banned(group)).any((p) => p.id == vic.id),
      );
      await uma.unban(group, vic.id);
      await soon('forgiven', () async => (await uma.banned(group)).isEmpty);
      // ending a group: everyone is out, and nobody can come back
      final last = await uma.newGroup(name: 'Last', people: [vic.id]);
      await both(last);
      expect(await uma.endGroup(last), 0);
      await until(
        'both out',
        () =>
            vic.chats.all.every((c) => c.id != last) &&
                uma.chats.all.every((c) => c.id != last)
            ? true
            : null,
      );
      await uma.close();
      await vic.close();
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'your profile and status',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_me');
      final vault = _Vault();
      Future<CoreAccount> signIn(String who, {CoreVault? keep}) =>
          CoreAccount.signIn(
            place: CorePlace(
              folder: '${folder.path}/$who',
              vault: keep ?? _Vault(),
            ),
            server: server!,
            name: who,
            password: 'pass',
            device: 'Test $who',
          );
      final lea = await signIn('lea', keep: vault);
      final max = await signIn('max');

      await lea.rename('Lea');
      expect((await lea.me()).name, 'Lea');
      await lea.setPicture(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwAD'
          'hgGAWjR9awAAAABJRU5ErkJggg==',
        ),
        type: 'image/png',
      );
      expect((await lea.me()).picture, startsWith('mxc://'));
      await lea.setPicture(null);
      expect((await lea.me()).picture, anyOf(isNull, isEmpty));

      // set before they know each other: it comes with the chat
      await lea.statuses.set(text: 'On a walk', emoji: '🌿');
      final chat = await lea.chatWith(max.id);
      await until(
        'the invite',
        () => max.chats.all.any((c) => c.id == chat) ? true : null,
      );
      await max.accept(chat);
      final seen = await until('the status', () {
        final s = max.statuses.of(lea.id);
        return s != null && s.active ? s : null;
      });
      expect(seen.text, 'On a walk');
      expect(seen.emoji, '🌿');
      expect(seen.zone, DateTime.now().timeZoneOffset.inMinutes);

      // changed, then gone
      await lea.statuses.set(
        text: 'Back at 8',
        until: DateTime.now().add(const Duration(hours: 1)),
      );
      await until(
        'the new one',
        () => max.statuses.of(lea.id)?.text == 'Back at 8' ? true : null,
      );
      expect(max.statuses.of(lea.id)!.until, isNotNull);

      // a song in its place, and a living portrait that stays with it
      await lea.statuses.setPortrait({'on': true});
      await lea.statuses.put({
        'text': 'Blue · Someone',
        'activity': {'kind': 'listening', 'title': 'Blue', 'pill': false},
      });
      final playing = await until('the song', () {
        final s = max.statuses.of(lea.id);
        return s?.song == null ? null : s;
      });
      expect(playing.song!['title'], 'Blue');
      expect(playing.shows, isFalse);
      expect(playing.portrait, {'on': true});
      await lea.statuses.set(
        text: 'Back at 8',
        until: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(lea.statuses.mine!.song, isNull);
      expect(lea.statuses.mine!.portrait, {'on': true});

      // someone who may no longer see it gets nothing, not even the time
      lea.statuses.mayShow = (_) => false;
      lea.statuses.soon(Duration.zero);
      await until(
        'hidden',
        () => max.statuses.of(lea.id)?.hidden == true ? true : null,
      );
      expect(max.statuses.of(lea.id)!.zone, isNull);

      // a group tag, picked before the other one is in the group
      final group = await lea.newGroup(name: 'Wave Lovers', people: [max.id]);
      final wave = await until(
        'the group',
        // its name comes a moment after the group
        () => lea.tags.groups
            .where((g) => g.id == group && g.name == 'Wave Lovers')
            .firstOrNull,
      );
      await lea.tags.pick(wave);
      expect(lea.tags.mine!.tag, 'WAVE');
      await until(
        'the group invite',
        () => max.chats.all.any((c) => c.id == group) ? true : null,
      );
      await max.accept(group);
      final tag = await until('the tag', () => max.tags.of(lea.id));
      expect(tag.tag, 'WAVE');
      final room = max.open(group);
      await until(
        'the role',
        () => room.person(lea.id).role == CoreRole.owner ? true : null,
      );
      expect(room.person(max.id).role, CoreRole.member);
      room.close();
      expect(await max.groupsWith(lea.id), 1);
      Future<void> hears(bool on) async {
        expect((await max.blocked()).contains(lea.id), on);
        // and the server knows: it comes back from there
        for (var i = 0; i < 120; i++) {
          final kept = await max.kept('m.ignored_user_list');
          final all = kept?['ignored_users'];
          if ((all is Map && all.containsKey(lea.id)) == on) {
            // ignore: avoid_print
            print('blocked $on after ${i / 2} s');
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        fail('blocked never became $on');
      }

      await max.block(lea.id, true);
      await hears(true);
      await max.block(lea.id, false);
      await hears(false);
      // and none again
      await lea.tags.pick(null);
      await until(
        'no tag',
        () => max.tags.of(lea.id) == null ? true : null,
      );
      await lea.tags.pick(wave);

      // kept for the next start
      await Future<void>.delayed(const Duration(seconds: 1));
      await lea.close();
      final again = await CoreAccount.reopen(
        CorePlace(folder: '${folder.path}/lea', vault: vault),
      );
      expect(again!.statuses.mine?.text, 'Back at 8');
      expect(again.tags.mine?.tag, 'WAVE');
      await again.signOut();
      await max.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 4)),
  );

  test(
    'reading a chat: every kind of message',
    () async {
      final folder = Directory.systemTemp.createTempSync('keepr_read');
      final gita = await CoreAccount.signIn(
        place: CorePlace(folder: '${folder.path}/gita', vault: _Vault()),
        server: server!,
        name: 'gita',
        password: 'pass',
        device: 'Keepr read test',
      );
      // Hari writes straight to the server, so anything can be sent
      final http = HttpClient();
      String? token;
      Future<Map<String, dynamic>> ask(
        String method,
        String path,
        Object body, [
        String type = 'application/json',
      ]) async {
        final r = await http.openUrl(method, Uri.parse('$server$path'));
        if (token != null) r.headers.set('authorization', 'Bearer $token');
        r.headers.set('content-type', type);
        final bytes = body is List<int> ? body : utf8.encode(jsonEncode(body));
        r.contentLength = bytes.length;
        r.add(bytes);
        final a = await r.close();
        final text = await utf8.decodeStream(a);
        expect(a.statusCode, 200, reason: '$method $path: $text');
        return jsonDecode(text) as Map<String, dynamic>;
      }

      const api = '/_matrix/client/v3';
      final login = await ask('POST', '$api/login', {
        'type': 'm.login.password',
        'identifier': {'type': 'm.id.user', 'user': 'hari'},
        'password': 'pass',
      });
      token = login['access_token'] as String;
      final hari = login['user_id'] as String;
      final id = await gita.newGroup(
        name: 'Reading',
        address: 'reading${DateTime.now().millisecondsSinceEpoch}',
      );
      final room = Uri.encodeComponent(id);
      await ask('POST', '$api/join/$room', {});
      var n = 0;
      Future<String> send(
        Map<String, Object?> content, [
        String type = 'm.room.message',
      ]) async =>
          (await ask('PUT', '$api/rooms/$room/send/$type/t${n++}', content))[
                  'event_id']
              as String;

      final chat = gita.open(id);
      final m = await gita.messages(id);
      CoreMessage? by(String event) =>
          m.all.where((x) => x.id == event).firstOrNull;
      Future<CoreMessage> shown(
        String what,
        String event, [
        bool Function(CoreMessage)? test,
      ]) => until(what, () {
        final x = by(event);
        return x != null && (test?.call(x) ?? true) ? x : null;
      });

      // formatted words, then an answer, an edit and a deleted one
      final first = await send({
        'msgtype': 'm.text',
        'body': 'Hello there',
        'format': 'org.matrix.custom.html',
        'formatted_body': 'Hello <b>there</b>',
      });
      final hello = await shown('formatted', first);
      expect(hello.html, contains('<b>there</b>'));
      final answer = await send({
        'msgtype': 'm.text',
        'body': 'And an answer',
        'm.relates_to': {
          'm.in_reply_to': {'event_id': first},
        },
      });
      final replied = await shown('an answer', answer, (x) => x.reply != null);
      m.fetchReply(replied);
      final reply = await shown(
        'what it answers',
        answer,
        (x) => x.reply?.words != null,
      );
      expect(reply.reply!.id, first);
      expect(reply.reply!.words!.text, 'Hello there');
      expect(reply.reply!.sender, hari);

      await send({
        'msgtype': 'm.text',
        'body': '* And another answer',
        'm.new_content': {'msgtype': 'm.text', 'body': 'And another answer'},
        'm.relates_to': {'rel_type': 'm.replace', 'event_id': answer},
      });
      final edited = await shown('the edit', answer, (x) => x.edited);
      expect(edited.words.text, 'And another answer');
      final oops = await send({'msgtype': 'm.text', 'body': 'Oops'});
      await shown('oops', oops);
      await ask('PUT', '$api/rooms/$room/redact/${Uri.encodeComponent(oops)}/r1', {});
      await shown('deleted', oops, (x) => x.words.kind == CoreKind.deleted);

      // reactions, theirs and yours
      await send({
        'm.relates_to': {
          'rel_type': 'm.annotation',
          'event_id': first,
          'key': '👍',
        },
      }, 'm.reaction');
      final liked = await shown(
        'their reaction',
        first,
        (x) => x.reactions.isNotEmpty,
      );
      await m.react(liked, '👍');
      await shown(
        'both',
        first,
        (x) => x.reactions.firstOrNull?.people.length == 2,
      );
      await m.react(by(first)!, '👍');
      await shown(
        'taken back',
        first,
        (x) => x.reactions.firstOrNull?.people.length == 1,
      );

      // a photo and a file come back byte for byte
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      );
      final up = await ask(
        'POST',
        '/_matrix/media/v3/upload?filename=a.png',
        png,
        'image/png',
      );
      final photoId = await send({
        'msgtype': 'm.image',
        'body': 'Look at this',
        'filename': 'a.png',
        'url': up['content_uri'],
        'info': {'mimetype': 'image/png', 'w': 1, 'h': 1, 'size': png.length},
      });
      final photo = await shown('the photo', photoId);
      expect(photo.words.kind, CoreKind.photo);
      expect(photo.caption, 'Look at this');
      expect(photo.media!.width, 1);
      expect(await gita.media(photo.media!), png);
      final file = await gita.mediaFile(photo.media!);
      expect(File(file.path).readAsBytesSync(), png);
      final path = file.path;
      file.close();
      await until(
        'the copy is gone',
        () => File(path).existsSync() ? null : true,
      );
      final voice = await send({
        'msgtype': 'm.audio',
        'body': 'Voice message',
        'url': up['content_uri'],
        'info': {'mimetype': 'audio/ogg', 'duration': 4200},
        'org.matrix.msc1767.audio': {
          'duration': 4200,
          'waveform': [0, 512, 1024],
        },
        'org.matrix.msc3245.voice': <String, Object?>{},
      });
      final spoken = await shown('the voice message', voice);
      expect(spoken.words.kind, CoreKind.voice);
      expect(spoken.media!.length, const Duration(milliseconds: 4200));
      expect(spoken.media!.wave, isNotEmpty);

      // Keepr's own marks: opens once, hidden, quantum-safe
      final once = await send({
        'msgtype': 'm.text',
        'body': 'Only once',
        'chat.keepr.view_once': true,
      });
      final secret = await shown('the one to open once', once);
      expect(secret.words, (kind: CoreKind.once, text: ''));
      expect(secret.secret!.words.text, 'Only once');
      await until(
        'the list keeps it to itself',
        () => gita.chats.all.any((c) => c.id == id && c.last?.kind == CoreKind.once)
            ? true
            : null,
      );
      await m.viewed(secret);
      final covered = await send({
        'msgtype': 'm.image',
        'body': 'a.png',
        'url': up['content_uri'],
        'page.codeberg.everypizza.msc4193.spoiler': true,
      });
      expect((await shown('the hidden photo', covered)).hidden, isTrue);
      final sealedId = await send({
        'msgtype': 'm.text',
        'body': 'Post-quantum message.',
        'chat.keepr.pq': {'v': 1, 'session': 's', 'n': 'n', 'c': 'c'},
      });
      expect((await shown('the sealed one', sealedId)).sealed, isFalse);
      m.opener = (chatId, sender, w) => {'body': '$sender ${w['session']}'};
      final open = await shown('opened', sealedId, (x) => x.sealed ?? false);
      expect(open.words.text, '$hari s');
      final toOnce = await send({
        'msgtype': 'm.text',
        'body': 'Got it',
        'm.relates_to': {
          'm.in_reply_to': {'event_id': once},
        },
      });
      final got = await shown('an answer to it', toOnce, (x) => x.reply != null);
      expect(got.reply!.words!.kind, CoreKind.once);

      // answering, pinning, deleting
      await m.send('My answer', to: by(first)!);
      final own = await until(
        'my answer',
        () => m.all
            .where((x) => x.words.text == 'My answer' && x.id != null)
            .firstOrNull,
      );
      expect(own.reply!.id, first);
      await until('what I may do', () => chat.mayPin ? true : null);
      await m.pin(own, true);
      await until('pinned', () => chat.pinned.contains(own.id) ? true : null);
      await m.pin(own, false);
      await m.edit(own, 'Mine', how: const CoreWriting(html: '<b>Mine</b>'));
      final changed = await shown('my edit', own.id!, (x) => x.edited);
      expect(changed.words.text, 'Mine');
      expect(changed.html, '<b>Mine</b>');
      expect(changed.reply?.id, first);

      // a photo, a file and a voice message of mine, with Keepr's marks
      await m.sendFile(
        CoreOutgoing(
          name: 'mine.png',
          mime: 'image/png',
          size: png.length,
          bytes: png,
          width: 1,
          height: 1,
          small: (bytes: png, width: 1, height: 1, mime: 'image/png'),
          hidden: true,
        ),
        caption: 'Under it',
      );
      final sent = await until(
        'my photo',
        () => m.all
            .where((x) => x.caption == 'Under it' && x.id != null)
            .firstOrNull,
      );
      expect(sent.words.kind, CoreKind.photo);
      await shown('it is hidden', sent.id!, (x) => x.hidden);
      expect(await gita.media(sent.media!), png);

      // what opened media takes on the phone, and emptying it
      final big = Uint8List.fromList(
        List.generate(3 << 20, (i) => (i * 7919) >> 3 & 255),
      );
      await gita.keepMedia(megabytes: 0, days: 0);
      await m.sendFile(
        CoreOutgoing(
          name: 'big.bin',
          mime: 'application/octet-stream',
          size: big.length,
          bytes: big,
        ),
      );
      final large = await until(
        'the big file',
        () => m.all
            .where((x) => x.media?.name == 'big.bin' && x.id != null)
            .firstOrNull,
      );
      expect(await gita.media(large.media!), big);
      expect((await gita.stored()).media, greaterThan(2 << 20));
      await gita.emptyMedia();
      expect((await gita.stored()).media, lessThan(1 << 20));
      expect((await gita.stored()).rest, greaterThan(0));
      await gita.keepMedia(megabytes: 0, days: 0);
      expect(await gita.media(large.media!), big);
      // over the limit it goes at once
      await gita.keepMedia(megabytes: 1, days: 0, now: true);
      for (var i = 0; i < 40; i++) {
        if ((await gita.stored()).media < 2 << 20) break;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      expect((await gita.stored()).media, lessThan(2 << 20));
      await gita.keepMedia(megabytes: 0, days: 0);
      await m.sendFile(
        CoreOutgoing(
          name: 'voice.ogg',
          mime: 'audio/ogg',
          size: png.length,
          bytes: png,
          length: const Duration(seconds: 3),
          wave: const [0, .5, 1],
        ),
      );
      final said = await until(
        'my voice message',
        () => m.all
            .where((x) => x.mine && x.words.kind == CoreKind.voice)
            .firstOrNull,
      );
      expect(said.media!.length, const Duration(seconds: 3));
      await m.sendFile(
        CoreOutgoing(
          name: 'once.txt',
          mime: 'text/plain',
          size: 3,
          bytes: Uint8List.fromList([1, 2, 3]),
          once: true,
        ),
      );
      await until(
        'my file to open once',
        () => m.all.any(
              (x) =>
                  x.mine &&
                  x.id != null &&
                  x.secret?.words.kind == CoreKind.file,
            )
            ? true
            : null,
      );
      // what was shared, one kind at a time
      await send({'msgtype': 'm.text', 'body': 'See https://keepr.example/a.'});
      for (final (view, fits) in [
        (CoreView.media, (CoreMessage x) => x.id == photoId),
        (CoreView.voice, (CoreMessage x) => x.id == voice),
        (CoreView.links, (CoreMessage x) => x.words.text.contains('/a.')),
      ]) {
        final some = await gita.messages(id, view: view);
        for (var i = 0; i < 20 && !await some.older(); i++) {}
        await until('only ${view.name}', () => some.all.any(fits) ? true : null);
        expect(
          some.all.any(
            (x) => (x.words.kind == CoreKind.text) != (view == CoreView.links) &&
                x.words.kind != CoreKind.once,
          ),
          isFalse,
          reason: '${view.name}: ${some.all.map((x) => x.words.kind)}',
        );
        some.close();
      }
      await m.place('geo:1.5,2.5', 'Here', {
        'chat.keepr.place': {'name': 'Park'},
      });
      await until(
        'my place',
        () => m.all.any(
              (x) =>
                  x.place == 'geo:1.5,2.5' &&
                  x.extra['chat.keepr.place'] != null,
            )
            ? true
            : null,
      );
      await m.poll('Which?', ['A', 'B'], most: 1, open: true);
      final asked = await until(
        'my poll',
        () => m.all
            .where((x) => x.poll?.question == 'Which?' && x.id != null)
            .firstOrNull,
      );
      await m.endPoll(asked);
      await shown('it ended', asked.id!, (x) => x.poll!.ended);

      // on to another chat, the photo without uploading it again
      final other = await gita.newGroup(name: 'Other');
      expect(await gita.forward(sent, other), isTrue);
      expect(await gita.forward(by(once)!, other), isFalse);
      final o = await gita.messages(other);
      final passed = await until(
        'the forwarded photo',
        () => o.all.where((x) => x.words.kind == CoreKind.photo).firstOrNull,
      );
      expect(passed.media!.source.url(), sent.media!.source.url());
      o.close();
      await until('unpinned', () => chat.pinned.isEmpty ? true : null);
      await m.delete(own);
      await shown(
        'deleted by me',
        own.id!,
        (x) => x.words.kind == CoreKind.deleted,
      );
      expect(await gita.kept('chat.keepr.nothing'), isNull);

      // a poll, answered
      final pollId = await send({
        'org.matrix.msc1767.text': 'Tea or coffee?',
        'org.matrix.msc3381.poll.start': {
          'kind': 'org.matrix.msc3381.poll.disclosed',
          'max_selections': 1,
          'question': {'org.matrix.msc1767.text': 'Tea or coffee?'},
          'answers': [
            {'id': 't', 'org.matrix.msc1767.text': 'Tea'},
            {'id': 'c', 'org.matrix.msc1767.text': 'Coffee'},
          ],
        },
      }, 'org.matrix.msc3381.poll.start');
      final poll = await shown('the poll', pollId, (x) => x.poll != null);
      expect(poll.poll!.question, 'Tea or coffee?');
      await m.vote(poll, ['t']);
      await shown(
        'the vote',
        pollId,
        (x) => x.poll!.answers.first.voters.contains(gita.id),
      );

      // a thread stays out of the chat and has its own place
      final inThread = await send({
        'msgtype': 'm.text',
        'body': 'Only in the thread',
        'm.relates_to': {
          'rel_type': 'm.thread',
          'event_id': first,
          'is_falling_back': true,
          'm.in_reply_to': {'event_id': first},
        },
      });
      await shown('its count', first, (x) => x.threadReplies == 1);
      expect(by(inThread), isNull);
      final t = await gita.messages(id, view: CoreView.thread, at: first);
      await t.older();
      await until(
        'the thread',
        () => t.all.any((x) => x.id == inThread) ? true : null,
      );
      for (var i = 0; i < 10 && !await t.older(); i++) {}
      await until(
        'what it is about, on top',
        () => t.all.firstOrNull?.id == first ? true : null,
      );
      await t.send('From me');
      await shown('two in it', first, (x) => x.threadReplies == 2);
      expect(m.all.any((x) => x.words.text == 'From me'), isFalse);
      t.close();
      List<CoreThread> threads = const [];
      for (var i = 0; i < 20 && threads.isEmpty; i++) {
        threads = await chat.threads();
        if (threads.isEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      }
      expect(threads.single.id, first);
      expect(threads.single.words.text, 'Hello there');

      // a backup has the words of all of it, the thread's too, in order
      final steps = <String>[];
      final kept = await CoreBackup.read(
        gita,
        progress: steps.add,
        gone: (_) => {photoId},
      );
      expect(jsonDecode(jsonEncode(kept)), kept);
      expect(kept['user'], gita.id);
      expect(steps, isNotEmpty);
      final reading = (kept['rooms'] as List).cast<Map>().singleWhere(
        (r) => r['id'] == id,
      );
      expect(reading['part'], isNull);
      final lines = (reading['m'] as List).cast<Map>();
      final texts = [for (final x in lines) x['b']];
      expect(texts, contains('Hello there'));
      expect(texts, contains('Only in the thread'));
      expect(texts, isNot(contains('Photo: Look at this')));
      expect([for (final x in lines) x['s']], contains(hari));
      expect(
        [for (final x in lines) x['t'] as int],
        orderedEquals([for (final x in lines) x['t'] as int]..sort()),
      );

      // typing, seen by, who people are
      await ask('PUT', '$api/rooms/$room/typing/${Uri.encodeComponent(hari)}', {
        'typing': true,
        'timeout': 20000,
      });
      await until('typing', () => chat.typing.contains(hari) ? true : null);
      await m.send('Seen?');
      final mine = await until(
        'mine',
        () => m.all
            .where((x) => x.words.text == 'Seen?' && x.id != null)
            .firstOrNull,
      );
      await ask(
        'POST',
        '$api/rooms/$room/receipt/m.read/${Uri.encodeComponent(mine.id!)}',
        {},
      );
      await shown('seen by', mine.id!, (x) => x.readers.contains(hari));
      await until('his name', () => chat.person(hari).name);

      // plenty after it; then the old one with the messages round it
      for (var i = 0; i < 80; i++) {
        await send({'msgtype': 'm.text', 'body': 'later $i'});
      }
      final around = await gita.messages(id, view: CoreView.around, at: first);
      await until(
        'the old one',
        () => around.all.any((x) => x.id == first) ? true : null,
      );
      expect(around.all.any((x) => x.words.text == 'later 79'), isFalse);
      for (var i = 0; i < 10 && !await around.newer(); i++) {}
      await until(
        'on to the newest',
        () => around.all.any((x) => x.words.text == 'later 79') ? true : null,
      );
      around.close();

      m.close();
      chat.close();
      http.close();
      await gita.signOut();
      folder.deleteSync(recursive: true);
    },
    skip: server == null ? 'needs a server' : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
