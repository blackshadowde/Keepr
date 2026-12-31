// SPDX-License-Identifier: AGPL-3.0-or-later

// Someone's page on the new engine: picture or living portrait, status, what
// they're listening to, Message and Block. Laid out like today's.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_status.dart';
import 'package:vibe/vibe/home/core_confirm_pane.dart';
import 'package:vibe/vibe/home/core_home.dart' show openCoreChatId;
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_portrait.dart';
import 'package:vibe/vibe/vibe_connections.dart' show VibeListeningCard;
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_sheet_drag.dart';
import 'package:vibe/vibe/vibe_status.dart' show vibeUntil;

abstract class CorePersonPane {
  /// [chat] is the one it was opened from.
  static Future<void> show(
    BuildContext context,
    CoreAccount account,
    CorePerson who, {
    String? chat,
  }) {
    final living = _living(account, who);
    return showVibeSheet<void>(
      sheetAnimationStyle: vibeSheetStyle,
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: living
          ? const Color(0xFF09090B)
          : Theme.of(context).colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => VibeSheetDragClose(
        child: _Person(account: account, who: who, chat: chat, under: context),
      ),
    );
  }

  static VibePortraitInfo look(CoreAccount account, String id) =>
      VibePortraitInfo.fromJson(account.statuses.of(id)?.portrait);

  static bool _living(CoreAccount account, CorePerson who) =>
      (who.picture?.isNotEmpty ?? false) && look(account, who.id).on;
}

/// A status in one line: a song has headphones in front, and it says until
/// when. Nothing when there's none, or they don't show it.
class CoreStatusLine extends StatelessWidget {
  final CoreStatus? status;
  final TextStyle style;
  const CoreStatusLine(this.status, {required this.style, super.key});

  /// The time where they are; [short] where there's little room.
  static String? clock(
    BuildContext context,
    CoreStatus? s, {
    bool short = false,
  }) {
    final t = s?.clock;
    if (t == null || s!.hidden) return null;
    final at = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(t));
    return !short && s.zone == DateTime.now().timeZoneOffset.inMinutes
        ? '$at, same time as you'
        : '$at there';
  }

  @override
  Widget build(BuildContext context) {
    final s = status;
    final until = s?.until;
    final text = [
      if (s != null && s.shows)
        '${s.emoji} ${s.text}'.trim() +
            // a song says itself when it's over
            (until == null || s.song != null
                ? ''
                : ' · ${vibeUntil(context, until)}'),
      ?clock(context, s),
    ].join('  ·  ');
    final line = Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (s == null || !s.shows || s.song == null || s.emoji.isNotEmpty) {
      return line;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Icon(
          KeeprIcons.headphones,
          size: (style.fontSize ?? 14) + 2,
          color: Theme.of(context).colorScheme.primary,
        ),
        Flexible(child: line),
      ],
    );
  }
}

/// What they're listening to, unless they keep it off their page.
class CoreSongCard extends StatelessWidget {
  final CoreStatus? status;
  const CoreSongCard(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final a = status?.song;
    if (a == null || a['card'] == false) return const SizedBox.shrink();
    String str(String k) => a[k] is String ? a[k]! as String : '';
    int num(String k) => a[k] is int ? a[k]! as int : 0;
    final app = str('app'), cover = str('cover'), url = str('url');
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: VibeListeningCard(
        title: str('title'),
        artist: str('artist'),
        album: str('album'),
        via: app.isEmpty ? 'music' : app,
        cover: cover.isEmpty ? null : cover,
        url: url.isEmpty ? null : url,
        duration: num('duration'),
        start: num('start'),
        sad: a['sad'] == true,
        button: true,
      ),
    );
  }
}

class _Person extends StatefulWidget {
  final CoreAccount account;
  final CorePerson who;
  final String? chat;

  /// Where a chat opens.
  final BuildContext under;
  const _Person({
    required this.account,
    required this.who,
    required this.chat,
    required this.under,
  });

  @override
  State<_Person> createState() => _PersonState();
}

class _PersonState extends State<_Person> {
  StreamSubscription<void>? _heard;
  Timer? _minute;
  int _both = 0;
  bool _blocked = false, _busy = false;
  CoreTrust? _trust;

  CoreAccount get _account => widget.account;
  CorePerson get _who => widget.who;
  bool get _me => _who.id == _account.id;
  String get _name {
    final n = VibeNameStyle.plain(_who.name ?? '').trim();
    return n.isEmpty ? formatDisplayHandle(_who.id) : n;
  }

  @override
  void initState() {
    super.initState();
    _heard = _account.statuses.changes.listen((_) => setState(() {}));
    // their clock, and a status whose time is up
    _minute = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
    if (!_me) unawaited(_look());
  }

  @override
  void dispose() {
    _heard?.cancel();
    _minute?.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    try {
      final blocked = await _account.blocked();
      final both = await _account.groupsWith(_who.id);
      if (!mounted) return;
      setState(() {
        _blocked = blocked.contains(_who.id);
        _both = both;
      });
    } catch (_) {
      // no connection: the rest still shows
    }
    await _sure();
  }

  Future<void> _sure() async {
    try {
      final t = await _account.trust(_who.id);
      if (mounted) setState(() => _trust = t);
    } catch (_) {
      // not known: nothing is said about it
    }
  }

  Future<void> _confirm() async {
    await CoreConfirmPane.ask(context, _account, _who.id);
    if (mounted) await _sure();
  }

  /// Whether it's really them, and the way to make sure.
  Widget _trustCard(CoreTrust t) {
    final sure = t.confirmed && t.unsure == 0;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: VibeSettingsRow(
          icon: sure
              ? KeeprIcons.verified_user
              : t.changed || t.unsure > 0
              ? KeeprIcons.gpp_maybe
              : KeeprIcons.shield,
          title: sure
              ? 'Confirmed'
              : t.changed
              ? 'Their keys changed'
              : t.unsure > 0
              ? t.unsure == 1
                    ? '1 device not confirmed'
                    : '${t.unsure} devices not confirmed'
              : 'Not confirmed',
          chevron: false,
          trailing: t.confirmed
              ? null
              : FilledButton.tonal(
                  onPressed: _confirm,
                  child: const Text('Confirm'),
                ),
        ),
      ),
    );
  }

  Future<void> _message() async {
    if (_busy) return;
    _busy = true;
    String? id;
    await coreTry(context, () async => id = await _account.chatWith(_who.id));
    _busy = false;
    if (id == null || !mounted) return;
    Navigator.of(context).pop();
    final under = widget.under;
    if (id != widget.chat && under.mounted) {
      await openCoreChatId(under, _account, id!);
    }
  }

  Future<void> _block() async {
    final on = !_blocked;
    final yes = await showVibeDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(on ? 'Block $_name?' : 'Unblock $_name?'),
        content: Text(
          on
              ? 'Their messages and invites will no longer reach you.'
              : 'You will see their messages and invites again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: on
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(ctx).colorScheme.error,
                    foregroundColor: Theme.of(ctx).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(on ? 'Block' : 'Unblock'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (await coreTry(context, () => _account.block(_who.id, on)) && mounted) {
      VibeHaptics.medium();
      setState(() => _blocked = on);
    }
  }

  @override
  Widget build(BuildContext context) => VibePortraitTheme(
    on: CorePersonPane._living(_account, _who),
    child: Builder(
      builder: (context) => ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: Center(
          heightFactor: 1,
          // on a big screen a column in the middle: the picture stays one
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width < 520
                  ? double.infinity
                  : 380,
            ),
            child: _column(context),
          ),
        ),
      ),
    ),
  );

  Widget _column(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    final status = _account.statuses.of(_who.id);
    final some =
        status != null &&
        (status.shows || CoreStatusLine.clock(context, status) != null);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(KeeprIcons.arrow_back),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                        letterSpacing: -.6,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: _who.id));
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(const SnackBar(content: Text('Copied')));
                      },
                      child: Text(
                        formatDisplayHandle(_who.id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AspectRatio(
            aspectRatio: 1,
            child: CorePortrait(
              account: _account,
              url: _who.picture,
              name: _name,
              info: CorePersonPane.look(_account, _who.id),
            ),
          ),
          if (some) ...[
            const SizedBox(height: 18),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: CoreStatusLine(
                  status,
                  style: TextStyle(fontSize: 14, color: cs.onSurface),
                ),
              ),
            ),
          ],
          CoreSongCard(status),
          if (!_me) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                spacing: 6,
                children: [
                  _Half(
                    icon: KeeprIcons.chat_bubble,
                    label: 'Message',
                    color: cs.primary,
                    ink: cs.onPrimary,
                    onTap: _message,
                  ),
                  _Half(
                    icon: _blocked
                        ? KeeprIcons.do_not_disturb_off
                        : KeeprIcons.block,
                    label: _blocked ? 'Unblock' : 'Block',
                    color: _blocked
                        ? cs.surfaceContainerHighest
                        : cs.errorContainer,
                    ink: _blocked ? cs.onSurface : cs.onErrorContainer,
                    onTap: _block,
                  ),
                ],
              ),
            ),
          ],
          if (_trust case final t?) _trustCard(t),
          if (_both > 0) ...[
            const SizedBox(height: 14),
            Text(
              _both == 1 ? '1 mutual group' : '$_both mutual groups',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: muted),
            ),
          ],
          const SafeArea(top: false, child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

/// One half of Message and Block.
class _Half extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color, ink;
  final VoidCallback onTap;
  const _Half({
    required this.icon,
    required this.label,
    required this.color,
    required this.ink,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Icon(icon, size: 18, color: ink),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
