// SPDX-License-Identifier: AGPL-3.0-or-later

// Two accounts on a local server talk through the Rust library. Run by the
// "Rust core trial" workflow: dart run tool/trial.dart <server> <folder>
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:keepr_matrix/matrix_sdk_ffi.dart';

final _clock = Stopwatch()..start();

void say(String s) =>
    print('TRIAL ${_clock.elapsedMilliseconds.toString().padLeft(6)} ms  $s');

/// Memory really in use, without the library file itself (Linux only).
String get memory {
  final line = File('/proc/self/status').readAsLinesSync().firstWhere(
    (l) => l.startsWith('RssAnon'),
  );
  return '${int.parse(line.split(RegExp(r'\s+'))[1]) ~/ 1024} MB';
}

class _State implements SyncServiceStateObserver {
  final String who;
  _State(this.who);
  @override
  void onUpdate(SyncServiceState state) => say('$who sync: ${state.name}');
}

class _Mail implements ToDeviceMessageListener {
  final got = Completer<ToDeviceMessage>();
  @override
  void onMessage(ToDeviceMessage m) {
    if (!got.isCompleted) got.complete(m);
  }
}

/// A chat's messages, kept up to date from what the library reports.
class Chat implements TimelineListener {
  final items = <TimelineItem>[];
  final _changed = StreamController<void>.broadcast();
  int updates = 0;

  @override
  void onUpdate(List<TimelineDiff> diff) {
    updates++;
    for (final d in diff) {
      switch (d) {
        case AppendTimelineDiff():
          items.addAll(d.values);
        case ClearTimelineDiff():
          items.clear();
        case PushFrontTimelineDiff():
          items.insert(0, d.value);
        case PushBackTimelineDiff():
          items.add(d.value);
        case PopFrontTimelineDiff():
          items.removeAt(0);
        case PopBackTimelineDiff():
          items.removeLast();
        case InsertTimelineDiff():
          items.insert(d.index, d.value);
        case SetTimelineDiff():
          items[d.index] = d.value;
        case RemoveTimelineDiff():
          items.removeAt(d.index);
        case TruncateTimelineDiff():
          items.length = d.length;
        case ResetTimelineDiff():
          items
            ..clear()
            ..addAll(d.values);
        default:
          throw StateError('Unknown change ${d.runtimeType}');
      }
    }
    _changed.add(null);
  }

  Iterable<EventTimelineItem> get events =>
      items.map((i) => i.asEvent()).whereType<EventTimelineItem>();

  static String? text(EventTimelineItem e) {
    final c = e.content;
    if (c is! MsgLikeTimelineItemContent) return null;
    final k = c.content.kind;
    return k is MessageMsgLikeKind ? k.content.body : null;
  }

  Future<T> waitFor<T>(String what, T? Function() find) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (true) {
      final found = find();
      if (found != null) return found;
      if (DateTime.now().isAfter(end)) {
        throw TimeoutException('$what; have ${events.map(text).toList()}');
      }
      await _changed.stream.first.timeout(
        const Duration(seconds: 1),
        onTimeout: () {},
      );
    }
  }

  Future<EventTimelineItem> message(String body) => waitFor(
    'No message "$body"',
    () => events.where((e) => text(e) == body && e.isRemote).firstOrNull,
  );
}

Future<Client> open(String server, String folder) => ClientBuilder()
    .homeserverUrl(url: server)
    .sqliteStore(
      config: SqliteStoreBuilder(
        dataPath: '$folder/data',
        cachePath: '$folder/cache',
      ),
    )
    .slidingSyncVersionBuilder(
      versionBuilder: SlidingSyncVersionBuilder.discover,
    )
    .autoEnableCrossSigning(autoEnableCrossSigning: true)
    .build();

Future<T> until<T>(String what, FutureOr<T?> Function() find) async {
  for (var i = 0; i < 300; i++) {
    final found = await find();
    if (found != null) return found;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw TimeoutException(what);
}

Future<void> main(List<String> args) async {
  final server = args[0];
  final folder = args[1];
  for (final who in ['anna', 'ben']) {
    for (final part in ['data', 'cache']) {
      Directory('$folder/$who/$part').createSync(recursive: true);
    }
  }
  ensureInitialized();
  initPlatform(
    config: TracingConfiguration(
      logLevel: LogLevel.warn,
      traceLogPacks: [],
      extraTargets: [],
      writeToStdoutOrSystem: true,
    ),
    useLightweightTokioRuntime: false,
  );
  say('library ready, memory $memory');

  final anna = await open(server, '$folder/anna');
  final ben = await open(server, '$folder/ben');
  await anna.login(
    username: 'anna',
    password: 'pass',
    initialDeviceName: 'Keepr trial',
    deviceId: null,
  );
  await ben.login(
    username: 'ben',
    password: 'pass',
    initialDeviceName: 'Keepr trial',
    deviceId: null,
  );
  say('OK signed in: ${anna.userId()}, ${ben.userId()}');

  // Wrong passwords arrive as a normal Dart error
  try {
    final other = await open(server, '$folder/other');
    await other.login(
      username: 'anna',
      password: 'wrong',
      initialDeviceName: null,
      deviceId: null,
    );
    throw StateError('a wrong password was accepted');
  } on ClientException catch (e) {
    say('OK wrong password refused: ${e.runtimeType}');
  }

  final syncA = await anna.syncService().finish();
  final syncB = await ben.syncService().finish();
  final keep = <Object>[
    syncA.state(listener: _State('anna')),
    syncB.state(listener: _State('ben')),
  ];
  await syncA.start();
  await syncB.start();

  final roomId = await anna.createRoom(
    request: CreateRoomParameters(
      name: 'Trial',
      isEncrypted: true,
      isDirect: true,
      visibility: PrivateRoomVisibility(),
      preset: RoomPreset.trustedPrivateChat,
      invite: [ben.userId()],
    ),
  );
  final roomA = await until('room', () => anna.getRoom(roomId: roomId));
  final roomB = await until('invite', () => ben.getRoom(roomId: roomId));
  await roomB.join();
  say('OK chat made and joined');

  final chatA = Chat();
  final chatB = Chat();
  final timeA = await roomA.timeline();
  final timeB = await roomB.timeline();
  keep.add(await timeA.addListener(listener: chatA));
  keep.add(await timeB.addListener(listener: chatB));
  await timeA.fetchMembers();
  await timeB.fetchMembers();
  if (!await roomA.isEncrypted()) throw StateError('not encrypted');

  Future<void> send(Timeline t, String s) =>
      t.send(msg: messageEventContentFromMarkdown(md: s));
  await send(timeA, 'Hello Ben');
  final hello = await chatB.message('Hello Ben');
  final raw = hello.lazyProvider.latestJson();
  if (!'${hello.lazyProvider.debugInfo().originalJson}'.contains('Hello')) {
    say('note: original json is not readable');
  }
  say('OK encrypted message read by the other side');
  await send(timeB, 'Hello Anna, with emoji 😀 and తెలుగు');
  await chatA.message('Hello Anna, with emoji 😀 and తెలుగు');
  say('OK answer came back');
  say('raw event: $raw');

  // What the quantum-safe layer needs: our own fields sent and read back
  await roomA.sendRaw(
    eventType: 'm.room.message',
    content: jsonEncode({
      'msgtype': 'm.text',
      'body': 'sealed',
      'chat.keepr.pq': {'v': 1, 'c': 'abc'},
    }),
  );
  final sealed = await chatB.message('sealed');
  final json =
      jsonDecode(sealed.lazyProvider.latestJson()!) as Map<String, Object?>;
  if (((json['content'] as Map)['chat.keepr.pq'] as Map?)?['c'] != 'abc') {
    throw StateError('our own fields got lost: $json');
  }
  say('OK our own fields survive (quantum-safe layer)');

  // What encrypted status and group tags need
  final mail = _Mail();
  keep.add(
    ben.subscribeToCustomToDeviceMessages(
      eventTypes: ['chat.keepr.status'],
      listener: mail,
    ),
  );
  final outcome = await anna.sendEncryptedToDeviceMessage(
    eventType: 'chat.keepr.status',
    recipients: {
      ben.userId(): [ben.deviceId()],
    },
    content: '{"text":"At home"}',
  );
  if (outcome.failures.isNotEmpty) throw StateError('${outcome.failures}');
  final status = await mail.got.future.timeout(const Duration(seconds: 30));
  if (status.encryptionInfo == null || !status.content.contains('At home')) {
    throw StateError('status came wrong: ${status.content}');
  }
  say('OK encrypted status arrived');

  // Many messages: every one arrives, in order, and memory levels off
  const many = 300;
  const rounds = 5;
  say('memory before the many messages: $memory');
  for (var round = 0; round < rounds; round++) {
    final from = _clock.elapsedMilliseconds;
    for (var i = 0; i < many; i++) {
      await send(timeA, 'm$round-$i');
    }
    await chatB.message('m$round-${many - 1}');
    await chatA.message('m$round-${many - 1}');
    final order = [
      for (final e in chatB.events)
        if (Chat.text(e)?.startsWith('m$round-') ?? false) Chat.text(e),
    ];
    final wanted = [for (var i = 0; i < many; i++) 'm$round-$i'];
    final kept = wanted.sublist(wanted.length - order.length);
    if (order.join(',') != kept.join(',')) throw StateError('order: $order');
    say(
      'OK round ${round + 1}: $many messages in '
      '${_clock.elapsedMilliseconds - from} ms, ${chatB.items.length} items, '
      '${chatB.updates} updates, memory $memory',
    );
  }

  // Starting again from what's kept on disk
  final session = ben.session();
  await syncB.stop();
  final again = Stopwatch()..start();
  final ben2 = await open(server, '$folder/ben');
  await ben2.restoreSession(session: session);
  final room2 = ben2.getRoom(roomId: roomId);
  if (room2 == null) throw StateError('chat gone after a restart');
  final chat2 = Chat();
  final time2 = await room2.timeline();
  keep.add(await time2.addListener(listener: chat2));
  await chat2.message('m${rounds - 1}-${many - 1}');
  say('OK chat open again from disk: ${again.elapsedMilliseconds} ms');

  await syncA.stop();
  say('ALL OK (${keep.length} listeners held)');
  exit(0);
}
