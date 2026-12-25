// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_phone.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/client_manager.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// The new engine to try: sign in, the chats, a chat. Plain on purpose; the
/// real screens move over one by one (docs/keepr-rust.md).
class VibeCoreTrialPage extends StatefulWidget {
  const VibeCoreTrialPage({super.key});

  static void open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const VibeCoreTrialPage()),
  );

  @override
  State<VibeCoreTrialPage> createState() => _VibeCoreTrialPageState();
}

String _say(Object e) {
  final p = CoreProblem.from(e);
  return switch (p.kind) {
    CoreTrouble.noServer =>
      "Can't find that server. Check its address and your connection.",
    CoreTrouble.oldServer =>
      "This server doesn't have the newer sync that the new engine needs.",
    CoreTrouble.wrongPassword => 'Wrong name or password.',
    CoreTrouble.tooMany => 'Too many tries. Wait a little.',
    CoreTrouble.signedOut => 'This sign-in ended. Sign out and in again.',
    CoreTrouble.offline => 'No connection.',
    CoreTrouble.other => "That didn't work.",
  };
}

int _memory() => ProcessInfo.currentRss ~/ (1024 * 1024);

class _VibeCoreTrialPageState extends State<VibeCoreTrialPage> {
  final _server = TextEditingController(
    text: AppSettings.defaultHomeserver.value,
  );
  final _name = TextEditingController();
  final _password = TextEditingController();
  late final AppLifecycleListener _life;

  CoreAccount? _account;
  StreamSubscription<CoreSync>? _syncs;
  var _clock = Stopwatch();
  bool _busy = true;
  Object? _problem;

  // the numbers to compare
  final _steps = <CoreStep, int>{};
  int? _opened;
  int? _shown;
  int? _onlineAfter;
  int? _added;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () => _account?.pause(),
      onShow: () => _account?.resume(),
    );
    unawaited(_run((place) => CoreAccount.reopen(place)));
  }

  @override
  void dispose() {
    _life.dispose();
    _syncs?.cancel();
    unawaited(_account?.close());
    _server.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<CoreAccount?> Function(CorePlace) work) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final before = _memory();
    final clock = _clock = Stopwatch()..start();
    _steps.clear();
    try {
      final account = await work(await CorePhone.place());
      if (account == null) return;
      if (!mounted) return await account.close();
      _opened = clock.elapsedMilliseconds;
      _account = account;
      void onSync(CoreSync s) {
        if (s == CoreSync.online) _onlineAfter ??= clock.elapsedMilliseconds;
        if (mounted) setState(() {});
      }

      _syncs = account.syncs.listen(onSync);
      onSync(account.sync);
      unawaited(
        account.chats.ready.then((_) {
          _shown = clock.elapsedMilliseconds;
          _added = _memory() - before;
          if (mounted) setState(() {});
        }),
      );
    } catch (e) {
      _problem = e;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _signIn() {
    FocusScope.of(context).unfocus();
    unawaited(
      _run(
        (place) => CoreAccount.signIn(
          place: place,
          server: _server.text.trim(),
          name: _name.text.trim(),
          password: _password.text,
          device: 'Keepr (new engine)',
          onStep: (s) => _steps[s] = _clock.elapsedMilliseconds,
        ),
      ),
    );
  }

  Future<void> _signOut() async {
    final account = _account;
    if (account == null) return;
    await _syncs?.cancel();
    setState(() {
      _account = null;
      _busy = true;
      _opened = _shown = _onlineAfter = _added = null;
    });
    try {
      await account.signOut();
    } catch (e) {
      _problem = e;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    if (account != null) {
      return _Chats(
        account: account,
        numbers: _Numbers(
          today: ClientManager.startTime,
          steps: _steps,
          opened: _opened,
          shown: _shown,
          online: _onlineAfter,
          added: _added,
        ),
        onSignOut: _signOut,
      );
    }
    final theme = Theme.of(context);
    return VibeTitledPage(
      title: 'New engine',
      children: [
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Text(
              'Try the new engine with a test account. It keeps its own data '
              "and doesn't touch the account you use now.",
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: AutofillGroup(
              child: Column(
                children: [
                  TextField(
                    controller: _server,
                    autocorrect: false,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'Server'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username],
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _signIn(),
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _signIn,
                      child: const Text('Sign in'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText(
              '${_say(_problem!)}\n\n${CoreProblem.from(_problem!).detail}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

class _Numbers extends StatelessWidget {
  final int? today;

  /// Only while signing in for the first time.
  final Map<CoreStep, int> steps;
  final int? opened;
  final int? shown;
  final int? online;
  final int? added;
  const _Numbers({
    required this.today,
    required this.steps,
    required this.opened,
    required this.shown,
    required this.online,
    required this.added,
  });

  @override
  Widget build(BuildContext context) {
    String ms(int? v) => v == null ? '…' : '$v ms';
    return VibeCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        for (final (icon, name, value) in [
          (Icons.history_rounded, "Today's engine, ready", ms(today)),
          if (steps.isEmpty)
            (Icons.bolt_rounded, 'New engine, ready', ms(opened))
          else ...[
            (
              Icons.travel_explore_rounded,
              'Server found',
              ms(steps[CoreStep.serverFound]),
            ),
            (Icons.key_rounded, 'Signed in', ms(steps[CoreStep.signedIn])),
            (Icons.bolt_rounded, 'Set up for the first time', ms(opened)),
          ],
          (Icons.forum_rounded, 'Chats shown', ms(shown)),
          (Icons.wifi_rounded, 'Connected', ms(online)),
          (
            Icons.memory_rounded,
            'Memory added',
            added == null ? '…' : '$added MB',
          ),
        ])
          VibeSettingsRow(
            icon: icon,
            title: name,
            value: value,
            chevron: false,
          ),
      ],
    );
  }
}

({IconData? icon, String text}) _words(CoreWords? w) => switch (w?.kind) {
  null || CoreKind.notice || CoreKind.other => (icon: null, text: ''),
  CoreKind.text => (icon: null, text: w!.text),
  CoreKind.photo => (icon: Icons.photo_rounded, text: 'Photo'),
  CoreKind.video => (icon: Icons.videocam_rounded, text: 'Video'),
  CoreKind.voice => (icon: Icons.mic_rounded, text: 'Voice message'),
  CoreKind.audio => (icon: Icons.music_note_rounded, text: w!.text),
  CoreKind.file => (icon: Icons.description_rounded, text: w!.text),
  CoreKind.location => (icon: Icons.place_rounded, text: 'Location'),
  CoreKind.sticker => (icon: Icons.emoji_emotions_rounded, text: 'Sticker'),
  CoreKind.poll => (icon: Icons.poll_rounded, text: w!.text),
  CoreKind.deleted => (icon: Icons.delete_rounded, text: 'Deleted message'),
  CoreKind.locked => (
    icon: Icons.lock_rounded,
    text: "Can't be read on this device yet",
  ),
};

class _Picture extends StatefulWidget {
  final CoreAccount account;
  final String? url;
  final String name;
  const _Picture({required this.account, required this.url, required this.name});

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  static final _kept = <String, Uint8List>{};
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(_Picture old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) unawaited(_load());
  }

  Future<void> _load() async {
    final url = widget.url;
    _bytes = url == null ? null : _kept[url];
    if (url == null || _bytes != null) return;
    try {
      final b = await widget.account.picture(url, 156);
      _kept[url] = b;
      if (mounted && widget.url == url) setState(() => _bytes = b);
    } catch (_) {
      // the letter stays
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final bytes = _bytes;
    return ClipRSuperellipse(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 52,
        height: 52,
        color: c.primaryContainer,
        alignment: Alignment.center,
        child: bytes != null
            ? Image.memory(
                bytes,
                width: 52,
                height: 52,
                cacheWidth: 156,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              )
            : Text(
                widget.name.characters.isEmpty
                    ? ''
                    : widget.name.characters.first.toUpperCase(),
                style: TextStyle(fontSize: 20, color: c.onPrimaryContainer),
              ),
      ),
    );
  }
}

class _Chats extends StatelessWidget {
  final CoreAccount account;
  final Widget numbers;
  final VoidCallback onSignOut;
  const _Chats({
    required this.account,
    required this.numbers,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (account.sync) {
          CoreSync.online => 'Chats',
          CoreSync.starting => 'Connecting…',
          CoreSync.offline => 'Waiting for connection',
          CoreSync.stopped => 'Stopped',
        }),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: onSignOut,
          ),
        ],
      ),
      body: StreamBuilder<void>(
        stream: account.chats.changes,
        builder: (context, _) {
          final all = account.chats.all;
          return ListView.builder(
            itemCount: all.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return numbers;
              if (i == all.length) account.chats.more();
              final chat = all[i - 1];
              final last = _words(chat.last);
              final time = chat.time;
              return ListTile(
                key: ValueKey(chat.id),
                minTileHeight: 72,
                leading: _Picture(
                  account: account,
                  url: chat.picture,
                  name: chat.name,
                ),
                title: Text(
                  chat.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Row(
                  children: [
                    if (last.icon != null) ...[
                      Icon(last.icon, size: 14, color: c.onSurfaceVariant),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        chat.invited
                            ? 'Invited you'
                            : '${chat.lastIsMine ? 'You: ' : ''}${last.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (time != null) Text(_when(context, time)),
                    if (chat.unread > 0) Badge.count(count: chat.unread),
                  ],
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _ChatPage(account: account, chat: chat),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

String _when(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  return DateUtils.isSameDay(t, DateTime.now())
      ? l.formatTimeOfDay(
          TimeOfDay.fromDateTime(t),
          alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
        )
      : l.formatShortMonthDay(t);
}

class _ChatPage extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  const _ChatPage({required this.account, required this.chat});

  @override
  State<_ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<_ChatPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  CoreMessages? _messages;
  StreamSubscription<void>? _changes;
  bool _loading = false;
  bool _atStart = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 800) unawaited(_older());
    });
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      final m = await widget.account.messages(widget.chat.id);
      if (!mounted) return m.close();
      _messages = m;
      _changes = m.changes.listen((_) {
        if (mounted) setState(() {});
      });
      if (widget.chat.invited) await m.join();
      setState(() {});
      await _older();
      await m.read();
    } catch (e) {
      _tell(e);
    }
  }

  Future<void> _older() async {
    final m = _messages;
    if (m == null || _loading || _atStart) return;
    _loading = true;
    try {
      _atStart = await m.older();
    } catch (_) {
      // no connection: what's on the phone stays
    } finally {
      _loading = false;
    }
  }

  void _tell(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_say(e))));
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    try {
      await _messages?.send(text);
    } catch (e) {
      _tell(e);
    }
  }

  @override
  void dispose() {
    _changes?.cancel();
    _messages?.close();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final all = _messages?.all ?? const <CoreMessage>[];
    return Scaffold(
      appBar: AppBar(title: Text(widget.chat.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: all.length,
                itemBuilder: (context, i) {
                  final m = all[all.length - 1 - i];
                  final w = _words(m.words);
                  if (w.text.isEmpty) return const SizedBox.shrink();
                  return Align(
                    key: ValueKey(m.key),
                    alignment: m.mine
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .78,
                      ),
                      decoration: BoxDecoration(
                        color: m.mine
                            ? c.primaryContainer
                            : c.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!m.mine && !widget.chat.direct)
                            Text(
                              m.name ?? m.sender,
                              style: TextStyle(fontSize: 12, color: c.primary),
                            ),
                          Text(w.text),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _when(context, m.time),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.onSurfaceVariant,
                                ),
                              ),
                              if (m.send != CoreSend.sent) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  m.send == CoreSend.failed
                                      ? Icons.error_rounded
                                      : Icons.schedule_rounded,
                                  size: 12,
                                  color: m.send == CoreSend.failed
                                      ? c.error
                                      : c.onSurfaceVariant,
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(hintText: 'Message'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Send',
                    icon: const Icon(Icons.send_rounded),
                    onPressed: _messages == null ? null : _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
