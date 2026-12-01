// SPDX-License-Identifier: AGPL-3.0-or-later
// Nearby's screens, from the owner's mockups: Turn on Nearby, Nearby (who's
// around, Everyone nearby, people, what's waiting), the open room, a private
// chat, and Nearby's settings.

import 'package:flutter/material.dart';

import 'package:vibe/vibe/nearby/vibe_nearby.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_ok_cancel_alert_dialog.dart';
import 'package:vibe/widgets/adaptive_dialogs/show_text_input_dialog.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => VibeSettingsTheme(child: page)),
);

void _say(BuildContext context, String text) => ScaffoldMessenger.of(
  context,
).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

String _errorText(String? e) => switch (e) {
  'bluetooth-off' => 'Bluetooth is off. Turn it on to find phones around you.',
  'no-bluetooth' => 'This phone has no Bluetooth Low Energy, so Nearby can\'t run here.',
  'permissions' => 'Nearby needs the Nearby devices and precise location permissions (Android asks for location to scan for Bluetooth).',
  null => '',
  _ => 'Nearby couldn\'t start ($e).',
};

/// Nearby: turn it on, or see who's around.
class VibeNearbyPage extends StatelessWidget {
  const VibeNearbyPage({super.key});

  static void open(BuildContext context) => _push(context, const VibeNearbyPage());

  /// At start: listen to Nearby, and let its notifications open it.
  static void boot() {
    if (!VibeNearby.supported) return;
    VibeNearby.onOpen = open;
    VibeNearby.init();
  }

  @override
  Widget build(BuildContext context) {
    VibeNearby.init();
    return ValueListenableBuilder<NearbyState>(
      valueListenable: VibeNearby.state,
      builder: (context, s, _) {
        if (!s.loaded) {
          return const Scaffold(body: Center(child: CircularProgressIndicator.adaptive()));
        }
        final used = s.wanted || s.messages.isNotEmpty;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          child: used ? _Home(s, key: const ValueKey('home')) : _Start(s, key: const ValueKey('start')),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ start

class _Start extends StatefulWidget {
  final NearbyState s;
  const _Start(this.s, {super.key});

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  bool _busy = false;

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    final err = await VibeNearby.turnOn();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) _say(context, _errorText(err));
  }

  @override
  Widget build(BuildContext context) {
    final text2 = VibeSettingsStyle.text2(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 68,
        leading: Center(
          child: VibeRoundButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  const Center(child: _Rings(size: 150, letters: ['Q', 'S', 'B', 'R'])),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(26, 20, 26, 0),
                    child: Text(
                      'Chat with phones around you',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.12, letterSpacing: -0.3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 10, 32, 22),
                    child: Text(
                      'Even with no signal, at a concert, on a trek or when the network is down.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, height: 1.4, color: text2),
                    ),
                  ),
                  const VibeCard(
                    children: [
                      VibeSettingsRow(
                        icon: Icons.wifi_off_rounded,
                        title: 'No internet needed',
                        subtitle: 'Phones talk over Bluetooth',
                        wrap: true,
                      ),
                      VibeSettingsRow(
                        icon: Icons.route_rounded,
                        title: 'Messages hop',
                        subtitle: 'Through other phones to reach people further away',
                        wrap: true,
                      ),
                      VibeSettingsRow(
                        icon: Icons.lock_outline_rounded,
                        title: 'Nothing goes to a server',
                        subtitle: 'Your Keepr account isn\'t used here',
                        wrap: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  VibeCard(children: [_NameRow(widget.s.nick, shuffle: true)]),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _busy ? null : _turnOn,
                      child: _busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
                          : const Text('Turn on Nearby', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Uses Bluetooth. You can stop it any time.',
                      style: TextStyle(fontSize: 13, color: text2),
                    ),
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

/// Your name nearby, with a button for another random one.
class _NameRow extends StatelessWidget {
  final String nick;
  final bool shuffle;
  const _NameRow(this.nick, {this.shuffle = false});

  Future<void> _edit(BuildContext context) async {
    final name = await showTextInputDialog(
      context: context,
      title: 'Your name nearby',
      message: 'People around you see this. It\'s never your Keepr name.',
      initialText: nick,
      okLabel: 'Save',
      maxLines: 1,
    );
    if (name != null && name.trim().isNotEmpty) await VibeNearby.setNick(name.trim());
  }

  @override
  Widget build(BuildContext context) => VibeSettingsRow(
    icon: Icons.edit_rounded,
    title: nick,
    subtitle: shuffle ? 'Your name nearby' : 'Your name nearby, never your Keepr name',
    onTap: () => _edit(context),
    trailing: shuffle
        ? IconButton(
            tooltip: 'Another name',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async => VibeNearby.setNick(await VibeNearby.randomName()),
          )
        : null,
  );
}

/// Rings round a Bluetooth mark, with the people around.
class _Rings extends StatelessWidget {
  final double size;
  final List<String> letters;
  final List<String> ids;
  const _Rings({required this.size, this.letters = const [], this.ids = const []});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final k = size / 150;
    const spots = [Offset(94, 19), Offset(16, 37), Offset(106, 91), Offset(37, 109)];
    final n = ids.isNotEmpty ? ids.length.clamp(0, 4) : letters.length.clamp(0, 4);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.onPrimaryContainer.withValues(alpha: .06)),
            ),
          ),
          Positioned.fill(
            left: 26 * k, top: 26 * k, right: 26 * k, bottom: 26 * k,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.onPrimaryContainer.withValues(alpha: .08)),
            ),
          ),
          Positioned.fill(
            left: 51 * k, top: 51 * k, right: 51 * k, bottom: 51 * k,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
              child: Icon(Icons.bluetooth_rounded, color: cs.onPrimary, size: 24 * k),
            ),
          ),
          for (var i = 0; i < n; i++)
            Positioned(
              left: spots[i].dx * k,
              top: spots[i].dy * k,
              child: ids.isNotEmpty
                  ? _Pic(ids[i], letter: null, size: 28 * k)
                  : _Pic('${letters[i]}$i', letter: letters[i], size: 28 * k),
            ),
        ],
      ),
    );
  }
}

/// A person's picture: their first letter on their own colour.
class _Pic extends StatelessWidget {
  final String id;
  final String? letter;
  final String? nick;
  final double size;
  const _Pic(this.id, {this.letter, this.nick, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final c = VibeNearby.colours(id);
    final shown = letter ?? ((nick ?? '').isEmpty ? '?' : nick!.characters.first.toUpperCase());
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .3),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
        boxShadow: size < 34 ? const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2))] : null,
      ),
      child: Text(
        shown,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * .42),
      ),
    );
  }
}

// ------------------------------------------------------------------- home

class _Home extends StatefulWidget {
  final NearbyState s;
  const _Home(this.s, {super.key});

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    setState(() => _busy = true);
    if (on) {
      final err = await VibeNearby.turnOn();
      if (mounted && err != null) _say(context, _errorText(err));
    } else {
      await VibeNearby.turnOff();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final cs = Theme.of(context).colorScheme;
    final text2 = VibeSettingsStyle.text2(context);
    final people = s.shownPeers;
    final around = people.where((p) => p.here).toList()
      ..sort((a, b) => (a.close == b.close) ? a.hops.compareTo(b.hops) : (a.close ? -1 : 1));
    final away = people.where((p) => !p.here && (p.favourite || s.messages.any((m) => m.chat == p.id))).toList();
    final close = around.where((p) => p.close).length;
    final status = !s.on
        ? (s.error != null ? _errorText(s.error) : 'Off. Turn it on to chat with phones around you.')
        : around.isEmpty
        ? 'Looking for phones around you'
        : '${around.length} ${around.length == 1 ? 'phone' : 'phones'} around you'
              '${close > 0 ? ', $close close by' : ''}';
    final room = s.inChat(NearbyState.everyone);
    final last = room.isEmpty ? null : room.last;
    final unreadRoom = s.unreadIn(NearbyState.everyone);
    return VibeTitledPage(
      title: 'Nearby',
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: VibeRoundButton(
            icon: Icons.tune_rounded,
            tooltip: 'Nearby settings',
            onTap: () => _push(context, const VibeNearbySettings()),
          ),
        ),
      ],
      children: [
        VibeCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
              child: Row(
                children: [
                  _Rings(size: 64, ids: around.map((p) => p.id).toList()),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.on ? 'On' : 'Off', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(status, style: TextStyle(fontSize: 13.5, color: text2, height: 1.35)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  s.on
                      ? FilledButton.tonalIcon(
                          onPressed: _busy ? null : () => _toggle(false),
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: const Text('Stop'),
                        )
                      : FilledButton(
                          onPressed: _busy ? null : () => _toggle(true),
                          child: const Text('Turn on'),
                        ),
                ],
              ),
            ),
          ],
        ),
        if (s.on && s.locationOff)
          const _Strip(
            Icons.location_off_rounded,
            'Location is off. Some phones only find others over Bluetooth with Location on.',
          ),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: Icons.groups_rounded,
              title: 'Everyone nearby',
              subtitle: last == null ? 'An open room for everyone around you' : '${last.mine ? 'You' : last.nick}: ${last.text}',
              trailing: unreadRoom > 0 ? _Count(unreadRoom) : null,
              onTap: () => _push(context, const VibeNearbyRoom()),
            ),
          ],
        ),
        if (around.isNotEmpty) ...[
          const VibeSectionLabel('People around you'),
          VibeCard(children: [for (final p in around) _PersonRow(p, s)]),
        ],
        if (away.isNotEmpty) ...[
          const VibeSectionLabel('Out of range'),
          VibeCard(children: [for (final p in away) _PersonRow(p, s)]),
        ],
        if (s.waiting.isNotEmpty || s.carrying > 0) ...[
          const VibeSectionLabel('Waiting to reach'),
          VibeCard(
            children: [
              for (final w in s.waiting)
                VibeSettingsRow(
                  icon: Icons.schedule_send_rounded,
                  title: '${w.count} ${w.count == 1 ? 'message' : 'messages'} for ${w.nick}',
                  subtitle: w.carriers > 0
                      ? 'Out of range. ${w.carriers} ${w.carriers == 1 ? 'phone carries' : 'phones carry'} them, for up to a day'
                      : 'They go as soon as a phone that can reach them comes by',
                  wrap: true,
                  onTap: () => _push(context, VibeNearbyChat(w.peer)),
                ),
              if (s.carrying > 0)
                VibeSettingsRow(
                  icon: Icons.luggage_rounded,
                  title: 'Carrying ${s.carrying} sealed ${s.carrying == 1 ? 'note' : 'notes'}',
                  subtitle: 'For people out of range. Only they can open them.',
                  wrap: true,
                ),
            ],
          ),
        ],
        if (s.on && around.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 18, 32, 0),
            child: Text(
              'Phones with Keepr or bitchat and Nearby on show up here when they are within Bluetooth range.',
              style: TextStyle(fontSize: 13.5, color: text2, height: 1.4),
            ),
          ),
        if (s.on && s.error == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 14, 32, 0),
            child: Text(
              'You are ${s.nick} · ${s.myId.length >= 4 ? s.myId.substring(0, 4) : ''}',
              style: TextStyle(fontSize: 12.5, color: cs.outline),
            ),
          ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  final int n;
  const _Count(this.n);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(12)),
      child: Text('$n', style: TextStyle(color: cs.onPrimary, fontSize: 12.5, fontWeight: FontWeight.w700)),
    );
  }
}

class _PersonRow extends StatelessWidget {
  final NearbyPeer p;
  final NearbyState s;
  const _PersonRow(this.p, this.s);

  @override
  Widget build(BuildContext context) {
    final unread = s.unreadIn(p.id);
    return VibeSettingsRow(
      leading: _Pic(p.id, nick: p.nick),
      title: p.keepr ? p.nick : '${p.nick} · bitchat',
      subtitle: p.favourite ? '${p.where} · Favourite' : p.where,
      trailing: unread > 0
          ? _Count(unread)
          : Icon(Icons.chat_bubble_outline_rounded, size: 20, color: VibeSettingsStyle.chevron(context)),
      onTap: () => _push(context, VibeNearbyChat(p.id)),
    );
  }
}

// ------------------------------------------------------------ chat pieces

String _day(BuildContext context, DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return 'Today';
  if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
  return MaterialLocalizations.of(context).formatShortMonthDay(d);
}

String _time(BuildContext context, DateTime d) => TimeOfDay.fromDateTime(d).format(context);

String _statusWord(NearbyMessage m) => switch (m.status) {
  'waiting' => 'Waiting',
  'carried' => m.carriers > 0 ? 'carried by ${m.carriers} ${m.carriers == 1 ? 'phone' : 'phones'}' : 'Waiting',
  'sent' => 'Sent',
  'delivered' => 'Delivered',
  'read' => 'Seen',
  'failed' => 'Not sent',
  _ => '',
};

class _Bubble extends StatelessWidget {
  final NearbyMessage m;
  final bool room;
  final bool first;
  const _Bubble(this.m, {required this.room, required this.first});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mine = m.mine;
    final bg = mine ? cs.primary : VibeSettingsStyle.card(context);
    final fg = mine ? cs.onPrimary : VibeSettingsStyle.text(context);
    final sub = mine ? cs.onPrimary.withValues(alpha: .75) : VibeSettingsStyle.text2(context);
    final meta = <String>[
      _time(context, m.time),
      if (mine && !room) _statusWord(m),
      if (!mine && m.hops > 0) 'via ${m.hops} ${m.hops == 1 ? 'phone' : 'phones'}',
      if (!mine && m.status == 'carried') 'carried by a phone',
    ].where((x) => x.isNotEmpty).join(' · ');
    final nameColour = VibeNearby.colours(m.from).last;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        child: Container(
          margin: EdgeInsets.only(top: first ? 8 : 2, left: mine ? 48 : 12, right: mine ? 12 : 48),
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (room && !mine && first)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '${m.nick}#${m.from.substring(0, 4)}${m.keepr ? '' : ' · bitchat'}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: nameColour),
                  ),
                ),
              SelectableText(m.text, style: TextStyle(fontSize: 15.5, height: 1.3, color: fg)),
              const SizedBox(height: 3),
              Text(meta, style: TextStyle(fontSize: 11.5, color: m.status == 'failed' ? cs.error : sub)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Strip(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    final text2 = VibeSettingsStyle.text2(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: VibeSettingsStyle.card(context), borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: text2),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: text2, height: 1.35))),
        ],
      ),
    );
  }
}

/// The messages with a day line between days; newest at the bottom.
class _Thread extends StatelessWidget {
  final List<NearbyMessage> msgs;
  final bool room;
  const _Thread(this.msgs, {required this.room});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final prev = i > 0 ? msgs[i - 1] : null;
      final newDay = prev == null || _day(context, prev.time) != _day(context, m.time);
      if (newDay) {
        items.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Text(_day(context, m.time),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: VibeSettingsStyle.text2(context))),
          ),
        ));
      }
      final first = prev == null || newDay || prev.from != m.from || m.ts - prev.ts > 5 * 60 * 1000;
      items.add(_Bubble(m, room: room, first: first));
    }
    return ListView(
      reverse: true,
      padding: const EdgeInsets.only(bottom: 8),
      children: items.reversed.toList(),
    );
  }
}

class _Input extends StatefulWidget {
  final String hint;
  final bool enabled;
  final Future<void> Function(String) onSend;
  const _Input({required this.hint, required this.onSend, this.enabled = true});

  @override
  State<_Input> createState() => _InputState();
}

class _InputState extends State<_Input> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _c.text.trim();
    if (t.isEmpty || !widget.enabled) return;
    _c.clear();
    await widget.onSend(t);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(color: VibeSettingsStyle.card(context), borderRadius: BorderRadius.circular(24)),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: TextField(
                  controller: _c,
                  enabled: widget.enabled,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            VibePressable(
              scale: 0.92,
              child: Material(
                color: widget.enabled ? cs.primary : cs.surfaceContainerHighest,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _send,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.arrow_upward_rounded, color: widget.enabled ? cs.onPrimary : cs.outline),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bar of a Nearby chat: back, a picture, a name and a line under it.
PreferredSizeWidget _bar(BuildContext context, {required Widget picture, required String title, required String sub, List<Widget>? actions}) =>
    AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: 68,
      leading: Center(
        child: VibeRoundButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
      ),
      titleSpacing: 0,
      title: Row(
        children: [
          picture,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: VibeSettingsStyle.text(context))),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: VibeSettingsStyle.text2(context))),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
    );

/// Keeps Nearby from notifying about the chat you're looking at.
mixin _Viewing<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  String get chat;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VibeNearby.viewing(chat);
    VibeNearby.markRead(chat);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      VibeNearby.viewing(chat);
      VibeNearby.markRead(chat);
    } else if (state == AppLifecycleState.paused) {
      VibeNearby.viewing(null);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    VibeNearby.viewing(null);
    super.dispose();
  }
}

// ------------------------------------------------------------------- room

class VibeNearbyRoom extends StatefulWidget {
  const VibeNearbyRoom({super.key});

  @override
  State<VibeNearbyRoom> createState() => _VibeNearbyRoomState();
}

class _VibeNearbyRoomState extends State<VibeNearbyRoom> with WidgetsBindingObserver, _Viewing<VibeNearbyRoom> {
  @override
  String get chat => NearbyState.everyone;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NearbyState>(
    valueListenable: VibeNearby.state,
    builder: (context, s, _) {
      final around = s.shownPeers.where((p) => p.here).length;
      final msgs = s.inChat(chat);
      if (msgs.any((m) => m.unread)) WidgetsBinding.instance.addPostFrameCallback((_) => VibeNearby.markRead(chat));
      return Scaffold(
        appBar: _bar(
          context,
          picture: const VibeIconTile(Icons.groups_rounded),
          title: 'Everyone nearby',
          sub: !s.on ? 'Nearby is off' : around == 0 ? 'No one around yet' : '$around around you',
        ),
        body: Column(
          children: [
            const _Strip(Icons.lock_open_rounded, 'Not encrypted: anyone nearby can read this room'),
            Expanded(child: _Thread(msgs, room: true)),
            _Input(
              hint: s.on ? 'Message everyone nearby' : 'Turn on Nearby to write',
              enabled: s.on,
              onSend: VibeNearby.sendPublic,
            ),
          ],
        ),
      );
    },
  );
}

// ---------------------------------------------------------------- private

class VibeNearbyChat extends StatefulWidget {
  final String peer;
  const VibeNearbyChat(this.peer, {super.key});

  @override
  State<VibeNearbyChat> createState() => _VibeNearbyChatState();
}

class _VibeNearbyChatState extends State<VibeNearbyChat> with WidgetsBindingObserver, _Viewing<VibeNearbyChat> {
  @override
  String get chat => widget.peer;

  Future<void> _more(NearbyPeer? p) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(p?.favourite == true ? Icons.star_rounded : Icons.star_outline_rounded),
              title: Text(p?.favourite == true ? 'Remove from favourites' : 'Add to favourites'),
              subtitle: const Text('Favourites may leave more messages with your phone to carry'),
              onTap: () => Navigator.of(c).pop('fav'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: Theme.of(c).colorScheme.error),
              title: Text('Delete this chat', style: TextStyle(color: Theme.of(c).colorScheme.error)),
              onTap: () => Navigator.of(c).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (pick == 'fav') await VibeNearby.setFavourite(chat, !(p?.favourite ?? false));
    if (pick == 'delete' && mounted) {
      final ok = await showOkCancelAlertDialog(
        context: context,
        title: 'Delete this chat?',
        message: 'Its messages are removed from this phone, and anything still waiting won\'t be sent.',
        okLabel: 'Delete',
        isDestructive: true,
      );
      if (ok == OkCancelResult.ok) {
        await VibeNearby.deleteChat(chat);
        if (mounted) Navigator.of(context).maybePop();
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NearbyState>(
    valueListenable: VibeNearby.state,
    builder: (context, s, _) {
      final p = s.peer(chat);
      final msgs = s.inChat(chat);
      final nick = p?.nick ?? (msgs.where((m) => !m.mine).lastOrNull?.nick ?? 'someone');
      if (msgs.any((m) => m.unread)) WidgetsBinding.instance.addPostFrameCallback((_) => VibeNearby.markRead(chat));
      final here = s.on && p != null && p.here;
      final sub = here
          ? (p.close ? 'Close by, encrypted phone to phone' : '${p.where}, encrypted phone to phone')
          : 'Out of range, messages wait for them';
      return Scaffold(
        appBar: _bar(
          context,
          picture: _Pic(chat, nick: nick, size: 38),
          title: p == null || p.keepr ? nick : '$nick · bitchat',
          sub: sub,
          actions: [
            IconButton(
              tooltip: 'More',
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: () => _more(p),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: Column(
          children: [
            const _Strip(Icons.lock_rounded, 'Only you two can read this. It never goes to a server.'),
            Expanded(child: _Thread(msgs, room: false)),
            if (!here)
              _Strip(
                Icons.schedule_send_rounded,
                p?.keepr == false
                    ? '$nick is out of range. Messages wait here and go when they are back.'
                    : '$nick is out of range. Messages wait and hop on when a phone comes by.',
              ),
            // with Nearby off, messages wait and go once it's on
            _Input(
              hint: s.on ? 'Message $nick' : 'Message $nick, sent when Nearby is on',
              onSend: (t) => VibeNearby.sendPrivate(chat, t),
            ),
          ],
        ),
      );
    },
  );
}

// --------------------------------------------------------------- settings

class VibeNearbySettings extends StatelessWidget {
  const VibeNearbySettings({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NearbyState>(
    valueListenable: VibeNearby.state,
    builder: (context, s, _) {
      final favs = s.peers.where((p) => p.favourite).length;
      return VibeTitledPage(
        title: 'Nearby',
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Text(
              'Chat over Bluetooth with phones around you',
              style: TextStyle(fontSize: 15, color: VibeSettingsStyle.text2(context)),
            ),
          ),
          VibeCard(
            children: [
              VibeSwitchRow(
                icon: Icons.bluetooth_rounded,
                title: 'Nearby',
                subtitle: 'On while Keepr runs, with a notification you can stop it from',
                value: s.wanted,
                onChanged: (on) async {
                  if (on) {
                    final err = await VibeNearby.turnOn();
                    if (context.mounted && err != null) _say(context, _errorText(err));
                  } else {
                    await VibeNearby.turnOff();
                  }
                },
              ),
              VibeSwitchRow(
                icon: Icons.logout_rounded,
                title: 'Stop when I leave Keepr',
                subtitle: 'Saves battery; messages can\'t hop through you then',
                value: s.stopOnLeave,
                onChanged: VibeNearby.setStopOnLeave,
              ),
              VibeSwitchRow(
                icon: Icons.diversity_3_rounded,
                title: 'Talk to bitchat phones too',
                subtitle: 'They use the same open format, so more people can reach you',
                value: s.others,
                onChanged: VibeNearby.setOthers,
              ),
            ],
          ),
          VibeCard(
            children: [
              _NameRow(s.nick),
              VibeSettingsRow(
                icon: Icons.star_outline_rounded,
                title: 'Favourites',
                subtitle: 'People you trust to carry your messages',
                value: favs > 0 ? '$favs' : null,
                onTap: () => _push(context, const _Favourites()),
              ),
            ],
          ),
          VibeCard(
            children: [
              VibeSettingsRow(
                icon: Icons.delete_forever_rounded,
                color: Theme.of(context).colorScheme.error,
                title: 'Wipe Nearby',
                subtitle: 'Your keys, messages and anything waiting to reach someone',
                wrap: true,
                onTap: () async {
                  final ok = await showOkCancelAlertDialog(
                    context: context,
                    title: 'Wipe Nearby?',
                    message: 'Your Nearby keys, messages and everything waiting to reach someone are removed from this phone. You get a new name and code.',
                    okLabel: 'Wipe',
                    isDestructive: true,
                  );
                  if (ok == OkCancelResult.ok) await VibeNearby.wipe();
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 14, 32, 0),
            child: Text(
              'Private chats are encrypted phone to phone. Everyone nearby is an open room. '
              'Phones that pass messages on can\'t read private ones.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: VibeSettingsStyle.text2(context)),
            ),
          ),
        ],
      );
    },
  );
}

class _Favourites extends StatelessWidget {
  const _Favourites();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<NearbyState>(
    valueListenable: VibeNearby.state,
    builder: (context, s, _) {
      final people = s.shownPeers.where((p) => p.keepr).toList()..sort((a, b) => a.nick.compareTo(b.nick));
      return VibeTitledPage(
        title: 'Favourites',
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
            child: Text(
              'A favourite may leave up to 5 sealed messages with your phone to carry, others 2.',
              style: TextStyle(fontSize: 14, height: 1.4, color: VibeSettingsStyle.text2(context)),
            ),
          ),
          if (people.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text('People you meet on Nearby show up here.',
                  style: TextStyle(fontSize: 14, color: VibeSettingsStyle.text2(context))),
            )
          else
            VibeCard(
              children: [
                for (final p in people)
                  VibeSettingsRow(
                    leading: _Pic(p.id, nick: p.nick),
                    title: p.nick,
                    subtitle: p.where,
                    trailing: VibeSwitch(value: p.favourite, onChanged: (on) => VibeNearby.setFavourite(p.id, on)),
                    onTap: () => VibeNearby.setFavourite(p.id, !p.favourite),
                  ),
              ],
            ),
        ],
      );
    },
  );
}
