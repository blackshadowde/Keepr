// SPDX-License-Identifier: AGPL-3.0-or-later

// The call on the new engine: everybody's picture, a bar with the buttons,
// and a small window while you go on chatting.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/call/core_line.dart';
import 'package:vibe/vibe/call/core_talk.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_call.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_sounds.dart';

/// The call's window: over every page, so it can shrink and stay.
abstract class CoreCallWindow {
  /// The chat you're in a call with.
  static final chat = ValueNotifier<String?>(null);

  static Future<void> open(
    BuildContext context,
    CoreAccount account,
    CoreChat to, {
    required bool video,
  }) async {
    if (VibeCall.busy) return;
    final overlay = Navigator.of(context, rootNavigator: true).overlay;
    final messenger = ScaffoldMessenger.of(context);
    if (overlay == null) return;
    VibeCall.busy = true;
    try {
      final may = await [
        Permission.microphone,
        if (video) Permission.camera,
      ].request();
      if (may[Permission.microphone] != PermissionStatus.granted) {
        VibeCall.busy = false;
        messenger.showSnackBar(
          const SnackBar(content: Text('Keepr needs the microphone for calls')),
        );
        return;
      }
      VibeCall.stopRinging();
      final sounds = _CallSounds();
      final talk = CoreTalk(
        calls: account.calls,
        chat: to,
        video: video && (may[Permission.camera]?.isGranted ?? false),
        line: LiveKitLine(),
        letIn: to.direct ? null : () => account.openCalls(to.id),
        sound: sounds.play,
      );
      if (!overlay.mounted) {
        VibeCall.busy = false;
        return talk.dispose();
      }
      late final OverlayEntry entry;
      entry = OverlayEntry(
        builder: (_) => CoreCallPage(
          account: account,
          talk: talk,
          onClosed: () {
            entry.remove();
            talk.dispose();
            sounds.close();
            chat.value = null;
            VibeCall.busy = false;
          },
        ),
      );
      chat.value = to.id;
      overlay.insert(entry);
      unawaited(talk.start());
    } catch (_) {
      chat.value = null;
      VibeCall.busy = false;
      rethrow;
    }
  }
}

class _CallSounds {
  final _player = AudioPlayer(handleAudioSessionActivation: false);
  bool _closed = false;

  Future<void> play(String? what) async {
    try {
      await _player.stop();
      if (what == null || _closed) return;
      await _player.setAsset(VibeSoundPack.asset(what));
      await _player.setLoopMode(what == 'wait' ? LoopMode.all : LoopMode.off);
      await _player.play();
    } catch (_) {
      // a call goes on without its sounds
    }
  }

  /// The last one is heard to its end.
  void close() => Timer(const Duration(seconds: 2), () {
    _closed = true;
    unawaited(_player.dispose());
  });
}

class CoreCallPage extends StatefulWidget {
  final CoreAccount account;
  final CoreTalk talk;
  final VoidCallback onClosed;
  const CoreCallPage({
    required this.account,
    required this.talk,
    required this.onClosed,
    super.key,
  });

  @override
  State<CoreCallPage> createState() => _CoreCallPageState();
}

class _CoreCallPageState extends State<CoreCallPage> {
  static const _phone = MethodChannel('vibe/system');
  CoreTalk get _talk => widget.talk;
  CoreLine get _line => _talk.line;
  CoreChat get _chat => _talk.chat;

  final _names = <String, CorePerson>{};
  bool _asking = false, _small = false, _closed = false;
  Offset? _at;

  /// Whose picture is the big one, when you picked it.
  String? _big;
  Timer? _tick;
  String? _held;
  StreamSubscription<Object?>? _pressed;

  @override
  void initState() {
    super.initState();
    _talk.addListener(_moved);
    unawaited(_who());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _talk.since != null) setState(() {});
    });
    unawaited(_hold());
  }

  /// Android keeps the microphone on with the screen off only while a call
  /// is shown among the notifications.
  Future<void> _hold() async {
    try {
      await WakelockPlus.enable();
      await _phone.invokeMethod<void>('callActive', {'on': true});
      if (!PlatformInfos.isMobile) return;
      final id = _held = const Uuid().v4();
      // hanging up from the notification
      _pressed = FlutterCallkitIncoming.onEvent.listen((e) {
        if (e is CallEventActionCallEnded && e.callKitParams.id == id) {
          _hangUp();
        }
      });
      await FlutterCallkitIncoming.startCall(
        CallKitParams(
          id: id,
          nameCaller: _chat.name,
          handle: _talk.video ? 'Video call' : 'Voice call',
          type: _talk.video ? 1 : 0,
          extra: {'roomId': _chat.id},
        ),
      );
    } catch (_) {
      // the call goes on, only without that
    }
  }

  Future<void> _letGo() async {
    try {
      await WakelockPlus.disable();
      await _phone.invokeMethod<void>('callActive', {'on': false});
      final id = _held;
      if (id != null) await FlutterCallkitIncoming.endCall(id);
    } catch (_) {
      // nothing was held
    }
  }

  @override
  void dispose() {
    _talk.removeListener(_moved);
    _tick?.cancel();
    unawaited(_pressed?.cancel());
    unawaited(_letGo());
    super.dispose();
  }

  void _moved() {
    if (!mounted) return;
    if (_talk.step == CoreTalkStep.over) return _close();
    if (_talk.seats.any((s) => !_names.containsKey(s.person))) {
      unawaited(_who());
    }
    setState(() {});
  }

  Future<void> _who() async {
    if (_asking) return;
    _asking = true;
    try {
      for (final p in await widget.account.members(_chat.id)) {
        _names[p.id] = p;
      }
      // somebody who isn't in the list isn't asked for again and again
      for (final s in _talk.seats) {
        _names.putIfAbsent(s.person, () => CorePerson(id: s.person));
      }
      if (mounted) setState(() {});
    } catch (_) {
      // their ID will do
    } finally {
      _asking = false;
    }
  }

  void _close() {
    if (_closed) return;
    _closed = true;
    widget.onClosed();
  }

  void _hangUp() {
    VibeHaptics.medium();
    _talk.step == CoreTalkStep.failed ? _close() : unawaited(_talk.hangUp());
  }

  /// Again from the start, in a new window.
  void _again() {
    final context = Navigator.of(this.context, rootNavigator: true).context;
    _close();
    unawaited(
      CoreCallWindow.open(
        context,
        widget.account,
        _chat,
        video: _talk.video,
      ),
    );
  }

  static String why(Object? e) => switch (e) {
    CoreNoCalls() => "Your server doesn't offer calls",
    CoreNoAnswer() => 'No answer',
    CoreCutOff() => 'The connection broke',
    _ => coreSay(e ?? '', chat: true),
  };

  String get _state {
    final since = _talk.since;
    return switch (_talk.step) {
      CoreTalkStep.joining => 'Connecting',
      CoreTalkStep.waiting => _chat.direct ? 'Ringing' : 'Waiting for others',
      CoreTalkStep.failed => why(_talk.problem),
      CoreTalkStep.over => 'Call ended',
      CoreTalkStep.talking when _line.mending => 'Reconnecting',
      CoreTalkStep.talking => since == null ? '' : _clock(since),
    };
  }

  static String _clock(DateTime since) {
    final d = DateTime.now().difference(since);
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  /// Everybody else. Someone with a seat who isn't heard yet is there too.
  List<CoreVoice> get _others {
    final here = _line.others;
    return [
      ...here.values,
      for (final s in _talk.seats)
        if (!here.containsKey(s.id)) CoreVoice(seat: s.id, mic: true),
    ]..sort((a, b) => a.seat.compareTo(b.seat));
  }

  static String _person(String seat) {
    final i = seat.lastIndexOf(':');
    return i < 0 ? seat : seat.substring(0, i);
  }

  Widget _face(CoreVoice v, {bool whole = false, bool label = true}) {
    final id = _person(v.seat);
    final p = _names[id];
    final here = _line.others.containsKey(v.seat) || id == widget.account.id;
    return _Face(
      key: ValueKey(v.seat),
      picture: switch (v.screen ?? v.camera) {
        final Object t => _line.view(t, whole: whole || v.screen != null),
        _ => null,
      },
      name: id == widget.account.id
          ? 'You'
          : p?.name ?? formatDisplayHandle(id),
      round: CorePicture(
        account: widget.account,
        url: p?.picture,
        name: p?.name ?? id,
        size: 96,
        corner: 48,
      ),
      speaking: v.speaking,
      muted: !v.mic,
      waiting: !here,
      label: label,
    );
  }

  Widget _middle(ColorScheme cs) {
    final others = _others;
    final me = _line.me;
    if (others.isEmpty) {
      // your own picture while it rings
      if (me?.camera != null) return _face(me!, label: false);
      final p = _chat.person == null ? null : _names[_chat.person];
      return Center(
        child: CorePicture(
          account: widget.account,
          url: p?.picture ?? _chat.picture,
          name: _chat.name,
          size: 128,
          corner: _chat.direct ? 64 : 32,
        ),
      );
    }
    final shown = others.where((v) => v.seat == _big).firstOrNull ??
        others.where((v) => v.screen != null).firstOrNull ??
        (others.length == 1 ? others.first : null);
    Widget tap(CoreVoice v, Widget child) => GestureDetector(
      onTap: () => setState(() => _big = _big == v.seat ? null : v.seat),
      child: child,
    );
    if (shown == null) {
      final all = [...others, ?me];
      return LayoutBuilder(
        builder: (context, box) {
          // as square as the space allows
          var best = 1, side = 0.0;
          for (var c = 1; c <= all.length; c++) {
            final rows = (all.length / c).ceil();
            final s = math.min(box.maxWidth / c, box.maxHeight / rows);
            if (s > side) (best, side) = (c, s);
          }
          final rows = (all.length / best).ceil();
          return Column(
            children: [
              for (var r = 0; r < rows; r++)
                Expanded(
                  child: Row(
                    children: [
                      for (final v in all.skip(r * best).take(best))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: tap(v, _face(v)),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      );
    }
    final rest = [
      for (final v in others)
        if (v.seat != shown.seat) v,
    ];
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: others.length > 1
                    ? tap(shown, _face(shown, whole: true))
                    : _face(shown, label: false),
              ),
              if (me != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  width: 104,
                  height: me.camera == null ? 104 : 148,
                  child: _face(me, label: false),
                ),
            ],
          ),
        ),
        if (rest.isNotEmpty)
          SizedBox(
            height: 116,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(top: 8),
              children: [
                for (final v in rest)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(width: 108, child: tap(v, _face(v))),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bar(ColorScheme cs) {
    final failed = _talk.step == CoreTalkStep.failed;
    final on = _talk.step == CoreTalkStep.waiting ||
        _talk.step == CoreTalkStep.talking;
    Widget round(IconData icon, String tip, VoidCallback? tap, {bool lit = false}) =>
        IconButton(
          tooltip: tip,
          iconSize: 26,
          padding: const EdgeInsets.all(15),
          style: IconButton.styleFrom(
            backgroundColor: lit ? cs.inverseSurface : cs.surfaceContainerHighest,
            foregroundColor: lit ? cs.onInverseSurface : cs.onSurface,
            disabledBackgroundColor: cs.surfaceContainerHighest.withAlpha(120),
          ),
          onPressed: tap == null
              ? null
              : () {
                  VibeHaptics.light();
                  tap();
                },
          icon: Icon(icon),
        );
    void set(Future<void> f) => unawaited(f.then((_) {}, onError: (_) {}));
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer.withAlpha(240),
        borderRadius: BorderRadius.circular(40),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            if (failed)
              round(KeeprIcons.refresh, 'Try again', _again)
            else ...[
              round(
                _line.mic ? KeeprIcons.mic : KeeprIcons.mic_off,
                _line.mic ? 'Mute' : 'Unmute',
                on ? () => set(_line.setMic(!_line.mic)) : null,
                lit: !_line.mic,
              ),
              round(
                _line.camera
                    ? KeeprIcons.videocam
                    : KeeprIcons.videocam_off,
                _line.camera ? 'Camera off' : 'Camera on',
                on ? () => unawaited(_camera()) : null,
              ),
              if (_line.camera)
                round(
                  KeeprIcons.flip_camera_android,
                  'Other camera',
                  () => set(_line.flip()),
                ),
              round(
                KeeprIcons.volume_up,
                _line.loud ? 'Speaker off' : 'Speaker on',
                on ? () => set(_line.setLoud(!_line.loud)) : null,
                lit: _line.loud,
              ),
            ],
            IconButton(
              tooltip: failed ? 'Close' : 'Hang up',
              iconSize: 26,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
              style: IconButton.styleFrom(
                backgroundColor: cs.error,
                foregroundColor: cs.onError,
                shape: const StadiumBorder(),
              ),
              onPressed: _hangUp,
              icon: Icon(failed ? KeeprIcons.close : KeeprIcons.call_end),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _camera() async {
    try {
      if (!_line.camera && !(await Permission.camera.request()).isGranted) {
        return;
      }
      await _line.setCamera(!_line.camera);
    } catch (_) {
      // another app holds it
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    // Android's floating window is tiny: only the picture there
    final tiny = mq.size.shortestSide < 300;
    final small = _small && !tiny;
    const w = 112.0, h = 156.0;
    final home = _at ?? Offset(mq.size.width - w - 12, mq.padding.top + 72);
    final at = Offset(
      home.dx.clamp(8, math.max(8, mq.size.width - w - 8)),
      home.dy.clamp(
        mq.padding.top + 8,
        math.max(mq.padding.top + 8, mq.size.height - h - mq.padding.bottom - 8),
      ),
    );
    final others = _others;
    final main = others.where((v) => v.speaking).firstOrNull ??
        others.firstOrNull ??
        _line.me;
    final page = small || tiny
        ? main == null
              ? _middle(cs)
              : _face(main, label: false)
        // always as big as the screen: while the window grows or shrinks it's
        // only cut
        : OverflowBox(
            alignment: Alignment.topCenter,
            minWidth: mq.size.width,
            maxWidth: mq.size.width,
            minHeight: mq.size.height,
            maxHeight: mq.size.height,
            child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Keep chatting',
                        icon: const Icon(KeeprIcons.keyboard_arrow_down),
                        onPressed: () => setState(() => _small = true),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _chat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _state,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: _talk.step == CoreTalkStep.failed
                                    ? cs.error
                                    : cs.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _middle(cs),
                  ),
                ),
                Padding(padding: const EdgeInsets.all(12), child: _bar(cs)),
              ],
            ),
            ),
          );
    return BackButtonListener(
      // back shrinks the call instead of leaving it
      onBackButtonPressed: () async {
        if (small || tiny) return false;
        setState(() => _small = true);
        return true;
      },
      child: Stack(
        children: [
          AnimatedPositioned.fromRect(
            rect: small ? at & const Size(w, h) : Offset.zero & mq.size,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: GestureDetector(
              onPanUpdate: small
                  ? (d) => setState(() => _at = at + d.delta)
                  : null,
              onTap: small ? () => setState(() => _small = false) : null,
              child: Material(
                color: cs.surface,
                elevation: small ? 8 : 0,
                borderRadius: BorderRadius.circular(small ? 24 : 0),
                clipBehavior: Clip.antiAlias,
                child: AbsorbPointer(absorbing: small, child: page),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Someone in the call: their camera, else their picture. A line round it
/// while they speak.
class _Face extends StatelessWidget {
  final Widget? picture;
  final Widget round;
  final String name;
  final bool speaking, muted, waiting, label;
  const _Face({
    required this.picture,
    required this.round,
    required this.name,
    required this.speaking,
    required this.muted,
    required this.waiting,
    required this.label,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: speaking ? cs.primary : cs.primary.withAlpha(0),
          width: 3,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          picture ??
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Opacity(opacity: waiting ? .5 : 1, child: round),
                  ),
                ),
              ),
          if (label || muted)
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: cs.surface.withAlpha(200),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      if (muted)
                        Icon(
                          KeeprIcons.mic_off,
                          size: 15,
                          color: cs.onSurfaceVariant,
                          semanticLabel: '$name is muted',
                        ),
                      if (label)
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Under a chat's header while its call goes on: who's in it, and Join.
class CoreCallStrip extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  const CoreCallStrip({required this.account, required this.chat, super.key});

  @override
  State<CoreCallStrip> createState() => _CoreCallStripState();
}

class _CoreCallStripState extends State<CoreCallStrip> {
  late final _seats = widget.account.calls.watch(widget.chat.id);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: CoreCallWindow.chat,
    builder: (context, mine, _) => StreamBuilder(
      stream: _seats,
      builder: (context, now) {
        final seats = now.data ?? const [];
        if (seats.isEmpty || mine == widget.chat.id) {
          return const SizedBox.shrink();
        }
        final cs = Theme.of(context).colorScheme;
        final n = {for (final s in seats) s.person}.length;
        return Material(
          color: cs.primaryContainer,
          shape: const StadiumBorder(),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Icon(
                  KeeprIcons.call,
                  size: 18,
                  color: cs.onPrimaryContainer,
                ),
                Text(
                  n == 1 ? 'Call, 1 person' : 'Call, $n people',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: cs.onPrimaryContainer,
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => unawaited(
                    CoreCallWindow.open(
                      context,
                      widget.account,
                      widget.chat,
                      video: seats.first.video,
                    ),
                  ),
                  child: const Text('Join'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
