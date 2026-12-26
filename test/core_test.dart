// SPDX-License-Identifier: AGPL-3.0-or-later

// Two accounts talk through lib/core/ on a real local server. Runs in the
// "Rust core" workflow; skipped anywhere without that server.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_room.dart';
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
      final id = await anna.chatWith(ben.id);
      await becomes('the invite', ben, id, (c) => c.invited);
      await becomes('who invites', ben, id, (c) => c.from == 'cara');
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
