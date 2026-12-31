// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_connection.dart';
import 'package:vibe/vibe/vibe_quiet_mail.dart';
import 'package:vibe/vibe/vibe_status.dart';
import 'package:vibe/widgets/presence_builder.dart';

/// The live second line under a chat's name: what matters now, one thing at
/// a time (typing, the song they play, online or last seen with their local
/// time), gliding up as it changes.
class VibeLiveLine extends StatefulWidget {
  final Room room;
  const VibeLiveLine({required this.room, super.key});

  @override
  State<VibeLiveLine> createState() => _VibeLiveLineState();
}

class _VibeLiveLineState extends State<VibeLiveLine> {
  Timer? _tick;
  StreamSubscription? _sync;

  void _redraw() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    // typing and status arrive with sync; the clock and "seen" move on
    _sync = widget.room.client.onSync.stream.listen((_) => _redraw());
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => _redraw());
    VibeQuietMail.changes.addListener(_redraw);
  }

  @override
  void dispose() {
    _sync?.cancel();
    _tick?.cancel();
    VibeQuietMail.changes.removeListener(_redraw);
    super.dispose();
  }

  String? _clock(int? zone) {
    if (zone == null) return null;
    final t = DateTime.now().toUtc().add(Duration(minutes: zone));
    final clock = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay(hour: t.hour, minute: t.minute));
    return DateTime.now().timeZoneOffset.inMinutes == zone
        ? '$clock, same time as you'
        : '$clock there';
  }

  String _ago(DateTime t) => vibeSeen(context, t);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final room = widget.room;
    final me = room.client.userID;
    final dm = room.directChatMatrixID;
    final plain = TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant);
    final lit = TextStyle(
      fontSize: 12.5,
      color: cs.primary,
      fontWeight: FontWeight.w600,
    );
    Widget text(String t, TextStyle style, {IconData? icon}) => Row(
      key: ValueKey(t),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: style.color),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );

    final typing = room.typingUsers.where((u) => u.id != me).toList();
    Widget line;
    if (typing.isNotEmpty) {
      line = text(
        dm != null
            ? 'typing…'
            : typing.length == 1
            ? '${typing.first.calcDisplayname()} is typing…'
            : '${typing.length} people are typing…',
        lit,
      );
    } else if (dm != null) {
      final s = VibeStatus.of(room, dm);
      final song = s != null && s.active && s.listening ? s.activity : null;
      if (song != null) {
        final artist = song['artist'] as String? ?? '';
        line = text(
          [song['title'] as String? ?? '', artist]
              .where((x) => x.isNotEmpty)
              .join(' · '),
          lit,
          icon: KeeprIcons.music_note,
        );
      } else {
        final clock = _clock(s?.tzOffsetMin);
        line = PresenceBuilder(
          key: ValueKey('presence $clock'),
          userId: dm,
          client: room.client,
          builder: (context, p) => VibeConnectionBuilder(client: room.client, builder: (context, conn) {
            // without a connection we can't know: show when they were last on
            final online = conn == VibeConn.online &&
                (p?.currentlyActive == true || p?.presence == PresenceType.online);
            final seen = p?.lastActiveTimestamp;
            final bits = [
              online ? 'Online' : (seen != null ? _ago(seen) : null),
              clock,
            ].whereType<String>().toList();
            if (bits.isEmpty) return const SizedBox.shrink();
            return text(bits.join(' · '), plain);
          }),
        );
      }
    } else {
      final n = room.summary.mJoinedMemberCount ?? 0;
      line = text(
        [
          if (n > 0) '$n members',
          room.encrypted ? 'encrypted' : 'not encrypted',
        ].join(' · '),
        plain,
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: const Cubic(0.05, 0.7, 0.1, 1),
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [...previous, ?current],
      ),
      // the new line rises in from below, the old one leaves upwards
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, child.key == line.key ? .7 : -.7),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: line,
    );
  }
}

/// A ring round someone's picture that fills as their song plays (from
/// their shared status); just the picture when nothing plays.
class VibeSongRing extends StatefulWidget {
  final Room room;
  final String? userId;
  final double radius;
  final Widget child;
  const VibeSongRing({
    required this.room,
    required this.userId,
    required this.radius,
    required this.child,
    super.key,
  });

  @override
  State<VibeSongRing> createState() => _VibeSongRingState();
}

class _VibeSongRingState extends State<VibeSongRing> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _progress() != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  double? _progress() {
    final id = widget.userId;
    if (id == null) return null;
    final s = VibeStatus.of(widget.room, id);
    final a = s != null && s.active && s.listening ? s.activity : null;
    final start = a?['start'], length = a?['duration'];
    if (start is! int || length is! int || length <= 0) return null;
    final p = (DateTime.now().millisecondsSinceEpoch - start) / length;
    return p.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final p = _progress();
    if (p == null) return widget.child;
    final cs = Theme.of(context).colorScheme;
    return CustomPaint(
      foregroundPainter: _RingPainter(
        p,
        widget.radius,
        cs.primary,
        cs.outlineVariant.withValues(alpha: .5),
      ),
      child: Padding(padding: const EdgeInsets.all(3), child: widget.child),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress, radius;
  final Color color, track;
  _RingPainter(this.progress, this.radius, this.color, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1.2),
      Radius.circular(radius + 3),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(r, paint..color = track);
    // the played part, going round
    final m = (Path()..addRRect(r)).computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * math.min(progress, 1)),
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}

/// When someone was last there, in words.
String vibeSeen(BuildContext context, DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'Seen just now';
  if (d.inMinutes < 60) return 'Seen ${d.inMinutes} min ago';
  if (d.inHours < 24) return 'Seen ${d.inHours} h ago';
  if (d.inDays < 7) return 'Seen ${d.inDays} d ago';
  return 'Seen ${MaterialLocalizations.of(context).formatShortMonthDay(t)}';
}
