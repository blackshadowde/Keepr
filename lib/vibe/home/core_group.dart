// SPDX-License-Identifier: AGPL-3.0-or-later

// A group's (or space's) own settings on the new engine: who's in it, inviting,
// its picture and name, who can find it, and who may do what.
import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart' show FileType;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_calls.dart' show CoreCallSeat;
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_laws.dart';
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/utils/vibe_share.dart';
import 'package:vibe/vibe/home/core_devices.dart' show coreHeading, corePane;
import 'package:vibe/vibe/home/core_packs_page.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_photo_crop.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// What a role is called; nothing for a plain member.
String? coreRoleName(CoreRole r) => switch (r) {
  CoreRole.owner => 'Owner',
  CoreRole.admin => 'Admin',
  CoreRole.mod => 'Moderator',
  CoreRole.member => null,
};

/// A name as an address: small letters, digits and dashes.
String _slug(String name) => name
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9._]+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

Future<bool> _sure(
  BuildContext context, {
  required String title,
  required String words,
  required String yes,
}) async =>
    await showVibeDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(words),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    ) ??
    false;

/// A picture of yours, cut square. Null when you changed your mind.
Future<Uint8List?> corePickSquare(
  BuildContext context, {
  bool camera = false,
}) async {
  final file = camera
      ? await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 60,
        )
      : (await selectFiles(context, type: FileType.image)).firstOrNull;
  if (file == null || !context.mounted) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  return (await VibePhotoCrop.square(context, bytes, file.name))?.$1;
}

class CoreGroupPage extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool space;
  const CoreGroupPage({
    required this.account,
    required this.chat,
    this.space = false,
    super.key,
  });

  static void open(
    BuildContext context,
    CoreAccount account,
    CoreChat chat, {
    bool space = false,
  }) => openCorePage(
    context,
    (_) => CoreGroupPage(account: account, chat: chat, space: space),
  );

  @override
  State<CoreGroupPage> createState() => _CoreGroupPageState();
}

class _CoreGroupPageState extends State<CoreGroupPage> {
  CoreAccount get _account => widget.account;
  String get _id => widget.chat.id;
  CoreLaws? _laws;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final l = await _account.laws(_id);
      if (mounted) setState(() => _laws = l);
    } catch (_) {
      // nothing to change then, only to look at
    }
  }

  /// As it is now: its name may just have changed.
  CoreChat get _now {
    for (final c in (widget.space ? _account.spaces : _account.chats).all) {
      if (c.id == _id) return c;
    }
    return widget.chat;
  }

  Future<void> _rename() async {
    final field = TextEditingController(text: _now.name);
    final name = await showVibeDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(widget.space ? 'Space name' : 'Group name'),
        content: TextField(
          controller: field,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, field.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // the closing pane still shows it for a moment
    Future<void>.delayed(const Duration(seconds: 1), field.dispose);
    if (name == null || name.isEmpty || name == _now.name || !mounted) return;
    await coreTry(context, () => _account.renameChat(_id, name));
  }

  Future<void> _picture() async {
    final pick = await corePane<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(widget.space ? 'Space picture' : 'Group picture'),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              VibeSettingsRow(
                icon: Icons.photo_camera_rounded,
                title: 'Take a photo',
                chevron: false,
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              VibeSettingsRow(
                icon: Icons.photo_library_rounded,
                title: 'Choose from gallery',
                chevron: false,
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (_now.picture != null)
                VibeSettingsRow(
                  icon: Icons.delete_rounded,
                  title: 'Remove picture',
                  color: Theme.of(ctx).colorScheme.error,
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ],
      ),
    );
    if (pick == null || !mounted) return;
    Uint8List? data;
    if (pick != 'remove') {
      data = await corePickSquare(context, camera: pick == 'camera');
      if (data == null || !mounted) return;
    }
    setState(() => _busy = true);
    await coreTry(
      context,
      () => _account.setChatPicture(
        _id,
        data,
        type: data == null ? 'image/jpeg' : corePictureKind(data),
      ),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _privacy() => corePane<void>(
    context,
    (_) => _Privacy(
      account: _account,
      chat: _now,
      may: _laws?.may('m.room.join_rules') ?? false,
    ),
  );

  /// Matrix has no real delete: everyone is removed and nobody can come in.
  Future<void> _delete() async {
    final what = widget.space ? 'space' : 'group';
    if (!await _sure(
          context,
          title: 'Delete ${_now.name}?',
          words:
              'Everyone is removed from the $what and nobody can join it '
              "again. This can't be undone.",
          yes: 'Delete',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    var left = 0;
    final ok = await coreTry(context, () async {
      await _account.closeUp(_id);
      final laws = await _account.laws(_id);
      for (final p in [
        ...await _account.members(_id),
        ...await _account.invited(_id),
      ]) {
        if (p.id == _account.id) continue;
        try {
          if (!laws.above(p.id)) throw 'the same role';
          await _account.removePerson(_id, p.id);
        } catch (_) {
          left++;
        }
      }
      await _account.leave(_id);
    });
    if (!mounted) return;
    if (!ok) return setState(() => _busy = false);
    if (left > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            left == 1
                ? "One person couldn't be removed: they have the same role as you"
                : "$left people couldn't be removed: they have the same role "
                      'as you',
          ),
        ),
      );
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<void>(
    stream: (widget.space ? _account.spaces : _account.chats).changes,
    builder: (context, _) {
      final chat = _now;
      final l = _laws;
      bool may(String what) => l?.may(what) ?? false;
      return VibeTitledPage(
        title: widget.space ? 'Space' : 'Group',
        children: [
          const VibeSectionLabel('Members'),
          VibeCard(
            children: [
              VibeSettingsRow(
                icon: Icons.group_rounded,
                title: 'Members',
                value: '${chat.members}',
                onTap: () => CoreMembers.show(
                  context,
                  _account,
                  chat,
                  space: widget.space,
                ),
              ),
              if (may('invite'))
                VibeSettingsRow(
                  icon: Icons.person_add_alt_rounded,
                  title: 'Invite people',
                  onTap: () => CoreInvite.show(context, _account, chat),
                ),
            ],
          ),
          VibeSectionLabel(widget.space ? 'Space' : 'Group'),
          VibeCard(
            children: [
              if (may('m.room.avatar'))
                VibeSettingsRow(
                  icon: Icons.image_rounded,
                  title: 'Picture',
                  trailing: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _busy ? null : _picture,
                ),
              if (may('m.room.name'))
                VibeSettingsRow(
                  icon: Icons.edit_rounded,
                  title: 'Name',
                  value: chat.name,
                  onTap: _rename,
                ),
              VibeSettingsRow(
                icon: chat.public ? Icons.public_rounded : Icons.lock_rounded,
                title: 'Privacy',
                value: chat.public ? 'Public' : 'Private',
                onTap: _privacy,
              ),
              VibeSettingsRow(
                icon: Icons.emoji_emotions_rounded,
                title: 'Stickers and emoji',
                onTap: () => CorePacksPage.open(context, _account, chat: _id),
              ),
              VibeSettingsRow(
                icon: Icons.admin_panel_settings_rounded,
                title: 'Permissions',
                onTap: l == null
                    ? null
                    : () => openCorePage(
                        context,
                        (_) => CoreLawsPage(
                          account: _account,
                          chat: _id,
                          laws: l,
                          onChanged: (x) {
                            if (mounted) setState(() => _laws = x);
                          },
                        ),
                      ),
              ),
            ],
          ),
          if (l != null && l.mine >= 100 && l.may('kick'))
            VibeCard(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              children: [
                VibeSettingsRow(
                  icon: Icons.delete_outline_rounded,
                  title: widget.space ? 'Delete space' : 'Delete group',
                  color: Theme.of(context).colorScheme.error,
                  chevron: false,
                  onTap: _busy ? null : _delete,
                ),
              ],
            ),
          const SizedBox(height: 24),
        ],
      );
    },
  );
}

/// Private or public, with the public one's address.
class _Privacy extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool may;
  const _Privacy({required this.account, required this.chat, required this.may});

  @override
  State<_Privacy> createState() => _PrivacyState();
}

class _PrivacyState extends State<_Privacy> {
  late bool _public = widget.chat.public;
  late final _name = TextEditingController(text: _first());
  bool _busy = false;

  String _first() {
    final at = widget.account.address(widget.chat.id);
    return at != null && at.contains(':')
        ? at.substring(1, at.indexOf(':'))
        : _slug(widget.chat.name);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _slug(_name.text);
    if (_public && name.isEmpty) return;
    setState(() => _busy = true);
    final id = widget.chat.id;
    final ok = await coreTry(
      context,
      () => _public
          ? widget.account.openUp(id, name)
          : widget.account.closeUp(id),
    );
    if (!mounted) return;
    if (ok) return Navigator.pop(context);
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.account.id;
    final cs = Theme.of(context).colorScheme;
    Widget choice(bool public, IconData icon, String title) => VibeSettingsRow(
      icon: icon,
      title: title,
      chevron: false,
      trailing: Icon(
        _public == public
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded,
        color: _public == public ? cs.primary : cs.outline,
      ),
      onTap: widget.may && !_busy
          ? () => setState(() => _public = public)
          : null,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        coreHeading('Privacy'),
        VibeCard(
          margin: EdgeInsets.zero,
          children: [
            choice(false, Icons.lock_rounded, 'Private: by invite'),
            choice(true, Icons.public_rounded, 'Public: anyone can join'),
          ],
        ),
        if (_public) ...[
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            enabled: widget.may && !_busy,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Address',
              suffixText: me.substring(me.indexOf(':')),
              filled: true,
              fillColor: VibeSettingsStyle.card(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (widget.may)
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Save'),
            ),
          )
        else
          Text(
            'Only admins can change this.',
            textAlign: TextAlign.center,
            style: TextStyle(color: VibeSettingsStyle.text2(context)),
          ),
      ],
    );
  }
}

/// A pane that can be pulled up, for long lists.
Future<T?> coreTall<T>(
  BuildContext context,
  Widget Function(ScrollController scroll) inside,
) => showVibeSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: VibeSettingsStyle.page(context),
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: DraggableScrollableSheet(
      expand: false,
      initialChildSize: .72,
      minChildSize: .4,
      maxChildSize: .96,
      builder: (_, scroll) => inside(scroll),
    ),
  ),
);

InputDecoration _field(BuildContext context, String hint, IconData icon) =>
    InputDecoration(
      isDense: true,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: VibeSettingsStyle.card(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    );

/// Everybody in a group: search, roles, and what you may do with them.
class CoreMembers extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final bool space;
  final ScrollController scroll;
  const CoreMembers({
    required this.account,
    required this.chat,
    required this.scroll,
    this.space = false,
    super.key,
  });

  static Future<void> show(
    BuildContext context,
    CoreAccount account,
    CoreChat chat, {
    bool space = false,
  }) => coreTall<void>(
    context,
    (scroll) => CoreMembers(
      account: account,
      chat: chat,
      space: space,
      scroll: scroll,
    ),
  );

  @override
  State<CoreMembers> createState() => _CoreMembersState();
}

class _CoreMembersState extends State<CoreMembers> {
  CoreAccount get _account => widget.account;
  String get _id => widget.chat.id;
  List<CorePerson>? _in;
  List<CorePerson> _asked = const [], _out = const [];
  CoreLaws? _laws;
  bool _failed = false;
  String _words = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final laws = await _account.laws(_id);
      final some = [...await _account.members(_id)];
      final asked = await _account.invited(_id);
      final out = laws.may('ban')
          ? await _account.banned(_id)
          : const <CorePerson>[];
      String name(CorePerson p) => (p.name ?? p.id).toLowerCase();
      some.sort((a, b) {
        final r = laws.role(a.id).index.compareTo(laws.role(b.id).index);
        return r != 0 ? r : name(a).compareTo(name(b));
      });
      if (!mounted) return;
      setState(() {
        _failed = false;
        _laws = laws;
        _in = some;
        _asked = asked;
        _out = out;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = _in == null);
    }
  }

  Future<void> _do(Future<void> Function() work) async {
    if (!await coreTry(context, work) || !mounted) return;
    VibeHaptics.light();
    // until it came back from the server
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (mounted) await _load();
  }

  Future<void> _raise(CorePerson p, int level) => _do(() async {
    final to = (await _account.laws(_id)).raise(p.id, level);
    if (to != null) await _account.setState(_id, CoreLaws.type, to);
  });

  Future<void> _manage(CorePerson p, {bool asked = false}) async {
    final l = _laws!;
    final role = l.role(p.id);
    final name = p.name ?? formatDisplayHandle(p.id);
    final pick = await corePane<String>(context, (ctx) {
      final red = Theme.of(ctx).colorScheme.error;
      Widget row(IconData icon, String title, String to, {bool bad = false}) =>
          VibeSettingsRow(
            icon: icon,
            title: title,
            color: bad ? red : null,
            chevron: false,
            onTap: () => Navigator.pop(ctx, to),
          );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(name),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              if (!asked && l.mayChange) ...[
                if (role != CoreRole.admin && l.mine >= 100)
                  row(Icons.shield_rounded, 'Make admin', 'admin'),
                if (role != CoreRole.mod && l.mine >= 50)
                  row(Icons.verified_user_rounded, 'Make moderator', 'mod'),
                if (role != CoreRole.member)
                  row(Icons.person_rounded, 'Make member', 'member'),
              ],
              if (l.may('kick'))
                row(
                  Icons.person_remove_rounded,
                  asked
                      ? 'Take back the invite'
                      : widget.space
                      ? 'Remove from space'
                      : 'Remove from group',
                  'out',
                  bad: true,
                ),
              if (!asked && l.may('ban'))
                row(Icons.block_rounded, 'Ban', 'ban', bad: true),
            ],
          ),
        ],
      );
    });
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'admin':
        if (await _sure(
          context,
          title: 'Make $name an admin?',
          words:
              "Admins can do everything you can, and you can't take it back "
              'from them. Only do this for people you trust.',
          yes: 'Make admin',
        )) {
          await _raise(p, 100);
        }
      case 'mod':
        await _raise(p, 50);
      case 'member':
        await _raise(p, 0);
      case 'out':
        if (asked ||
            await _sure(
              context,
              title: 'Remove $name?',
              words: 'They can be invited again later.',
              yes: 'Remove',
            )) {
          await _do(() => _account.removePerson(_id, p.id));
        }
      case 'ban':
        if (await _sure(
          context,
          title: 'Ban $name?',
          words: "They're removed and can't come back until you allow it.",
          yes: 'Ban',
        )) {
          await _do(() => _account.removePerson(_id, p.id, ban: true));
        }
    }
  }

  Widget _row(CorePerson p, {String? note, Widget? trailing}) {
    final me = p.id == _account.id;
    final l = _laws;
    final asked = note != null;
    // only who's below you, and only when there's something to do
    final can =
        trailing == null &&
        l != null &&
        l.above(p.id) &&
        (l.may('kick') || (!asked && (l.mayChange || l.may('ban'))));
    final role = note ?? (l == null ? null : coreRoleName(l.role(p.id)));
    final name = p.name ?? formatDisplayHandle(p.id);
    return VibeSettingsRow(
      key: ValueKey(p.id),
      leading: CorePicture(
        account: _account,
        url: p.picture,
        name: p.name ?? p.id,
        size: 40,
      ),
      title: me ? '$name (you)' : name,
      value: trailing == null ? role : null,
      chevron: false,
      trailing:
          trailing ??
          (can
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (role != null)
                      Text(
                        role,
                        style: TextStyle(
                          fontSize: 14,
                          color: VibeSettingsStyle.text2(context),
                        ),
                      ),
                    IconButton(
                      tooltip: 'More',
                      icon: const Icon(Icons.more_horiz_rounded),
                      onPressed: () => _manage(p, asked: asked),
                    ),
                  ],
                )
              : null),
      onTap: me
          ? null
          : () => CorePersonPane.show(context, _account, p, chat: _id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _words.trim().toLowerCase();
    bool fits(CorePerson p) =>
        q.isEmpty ||
        (p.name ?? '').toLowerCase().contains(q) ||
        p.id.toLowerCase().contains(q);
    final all = _in;
    final some = (all ?? const <CorePerson>[]).where(fits).toList();
    final asked = _asked.where(fits).toList();
    final out = _out.where(fits).toList();
    return CustomScrollView(
      controller: widget.scroll,
      slivers: [
        SliverToBoxAdapter(
          child: coreHeading(
            all == null ? 'Members' : coreMembers(all.length),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _words = v),
              textInputAction: TextInputAction.search,
              decoration: _field(
                context,
                'Search members',
                Icons.search_rounded,
              ),
            ),
          ),
        ),
        if (all == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: _failed
                  ? TextButton.icon(
                      onPressed: () {
                        setState(() => _failed = false);
                        unawaited(_load());
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    )
                  : const CircularProgressIndicator.adaptive(),
            ),
          )
        else
          SliverList.builder(
            itemCount: some.length,
            itemBuilder: (_, i) => _row(some[i]),
          ),
        if (asked.isNotEmpty) ...[
          const SliverToBoxAdapter(child: VibeSectionLabel('Invited')),
          SliverList.builder(
            itemCount: asked.length,
            itemBuilder: (_, i) => _row(asked[i], note: 'Invited'),
          ),
        ],
        if (out.isNotEmpty) ...[
          const SliverToBoxAdapter(child: VibeSectionLabel('Banned')),
          SliverList.builder(
            itemCount: out.length,
            itemBuilder: (_, i) => _row(
              out[i],
              trailing: TextButton(
                onPressed: () => _do(() => _account.unban(_id, out[i].id)),
                child: const Text('Allow'),
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// Asking people into a group: by their Keepr ID, or from your chats.
class CoreInvite extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final ScrollController scroll;
  const CoreInvite({
    required this.account,
    required this.chat,
    required this.scroll,
    super.key,
  });

  static Future<void> show(
    BuildContext context,
    CoreAccount account,
    CoreChat chat,
  ) => coreTall<void>(
    context,
    (scroll) => CoreInvite(account: account, chat: chat, scroll: scroll),
  );

  @override
  State<CoreInvite> createState() => _CoreInviteState();
}

class _CoreInviteState extends State<CoreInvite> {
  CoreAccount get _account => widget.account;
  final _id = TextEditingController();
  final _sent = <String>{};
  Set<String>? _there;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    unawaited(_who());
  }

  Future<void> _who() async {
    try {
      final id = widget.chat.id;
      final all = {
        for (final p in [
          ...await _account.members(id),
          ...await _account.invited(id),
        ])
          p.id,
      };
      if (mounted) setState(() => _there = all);
    } catch (_) {
      // then everybody is offered; the server says who's in already
      if (mounted) setState(() => _there = const {});
    }
  }

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _ask(String person) async {
    if (!await coreTry(
          context,
          () => _account.invite(widget.chat.id, person),
        ) ||
        !mounted) {
      return;
    }
    VibeHaptics.light();
    setState(() => _sent.add(person));
  }

  Future<void> _typed() async {
    final to = normalizeHandle(_id.text);
    setState(() => _wrong = to == null);
    if (to == null) return;
    await _ask(to);
    if (!mounted || !_sent.contains(to)) return;
    _id.clear();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Invited')));
  }

  @override
  Widget build(BuildContext context) {
    final there = _there;
    final some = [
      if (there != null)
        for (final c in _account.chats.all)
          if (c.direct && !c.invited && c.person != null)
            if (!there.contains(c.person)) c,
    ];
    final at = _account.address(widget.chat.id);
    return CustomScrollView(
      controller: widget.scroll,
      slivers: [
        SliverToBoxAdapter(child: coreHeading('Invite people')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _id,
              autocorrect: false,
              keyboardType: TextInputType.emailAddress,
              onSubmitted: (_) => _typed(),
              decoration:
                  _field(
                    context,
                    '@name:server',
                    Icons.alternate_email_rounded,
                  ).copyWith(
                    errorText: _wrong
                        ? "That doesn't look like a Keepr ID"
                        : null,
                    suffixIcon: IconButton(
                      tooltip: 'Invite',
                      icon: const Icon(Icons.send_rounded),
                      onPressed: _typed,
                    ),
                  ),
            ),
          ),
        ),
        // a private group's link lets nobody in
        if (at != null && widget.chat.public)
          SliverToBoxAdapter(
            child: VibeCard(
              children: [
                VibeSettingsRow(
                  icon: Icons.link_rounded,
                  title: 'Share the link',
                  chevron: false,
                  onTap: () =>
                      VibeShare.share('https://matrix.to/#/$at', context),
                ),
              ],
            ),
          ),
        SliverList.builder(
          itemCount: some.length,
          itemBuilder: (context, i) {
            final c = some[i];
            final sent = _sent.contains(c.person);
            return VibeSettingsRow(
              key: ValueKey(c.id),
              leading: CorePicture(
                account: _account,
                url: c.picture,
                name: c.name,
                size: 40,
              ),
              title: c.name,
              chevron: false,
              trailing: FilledButton.tonal(
                onPressed: sent ? null : () => _ask(c.person!),
                child: Text(sent ? 'Invited' : 'Invite'),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// Who may do what: everyone, moderators or admins.
class CoreLawsPage extends StatefulWidget {
  final CoreAccount account;
  final String chat;
  final CoreLaws laws;
  final ValueChanged<CoreLaws>? onChanged;
  const CoreLawsPage({
    required this.account,
    required this.chat,
    required this.laws,
    this.onChanged,
    super.key,
  });

  @override
  State<CoreLawsPage> createState() => _CoreLawsPageState();
}

class _CoreLawsPageState extends State<CoreLawsPage> {
  late CoreLaws _laws = widget.laws;
  bool _busy = false;

  static const _messages = [
    (Icons.chat_bubble_rounded, 'Send messages', 'events_default'),
    (Icons.delete_rounded, "Delete others' messages", 'redact'),
    (Icons.campaign_rounded, 'Notify everyone', 'notifications/room'),
    (Icons.push_pin_rounded, 'Pin messages', 'm.room.pinned_events'),
    (Icons.call_rounded, 'Join calls', CoreCallSeat.type),
  ];
  static const _people = [
    (Icons.person_add_alt_rounded, 'Invite people', 'invite'),
    (Icons.person_remove_rounded, 'Remove people', 'kick'),
    (Icons.block_rounded, 'Ban people', 'ban'),
  ];
  static const _group = [
    (Icons.edit_rounded, 'Change the name', 'm.room.name'),
    (Icons.image_rounded, 'Change the picture', 'm.room.avatar'),
    (
      Icons.emoji_emotions_rounded,
      'Change stickers and emoji',
      CorePack.groupType,
    ),
    (Icons.lock_rounded, 'Change the privacy', 'm.room.join_rules'),
    (Icons.admin_panel_settings_rounded, 'Change permissions', CoreLaws.type),
  ];

  static int _step(int level) => level >= 100
      ? 100
      : level >= 50
      ? 50
      : 0;
  static String _name(int step) => switch (step) {
    100 => 'Admins',
    50 => 'Moderators',
    _ => 'Everyone',
  };

  Future<void> _change(String title, String what) async {
    final now = _step(_laws.need(what));
    final pick = await corePane<int>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          coreHeading(title),
          VibeCard(
            margin: EdgeInsets.zero,
            children: [
              for (final step in const [0, 50, 100])
                // not more than you may do yourself
                if (step <= _laws.mine)
                  VibeSettingsRow(
                    title: _name(step),
                    chevron: false,
                    trailing: step == now
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(ctx).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.pop(ctx, step),
                  ),
            ],
          ),
        ],
      ),
    );
    if (pick == null || pick == now || !mounted) return;
    setState(() => _busy = true);
    CoreLaws? next;
    await coreTry(context, () async {
      // from the newest list, so nobody else's change is undone
      final l = await widget.account.laws(widget.chat);
      final to = l.change(what, pick);
      if (to == null) return;
      await widget.account.setState(widget.chat, CoreLaws.type, to);
      next = l.as(to);
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _laws = next ?? _laws;
    });
    if (next != null) widget.onChanged?.call(next!);
  }

  @override
  Widget build(BuildContext context) {
    Widget card(List<(IconData, String, String)> rows) => VibeCard(
      children: [
        for (final (icon, title, what) in rows)
          VibeSettingsRow(
            icon: icon,
            title: title,
            value: _name(_step(_laws.need(what))),
            chevron: _laws.mayChange,
            onTap:
                _laws.mayChange && !_busy && _laws.need(what) <= _laws.mine
                ? () => _change(title, what)
                : null,
          ),
      ],
    );
    return VibeTitledPage(
      title: 'Permissions',
      children: [
        const VibeSectionLabel('Messages'),
        card(_messages),
        const VibeSectionLabel('People'),
        card(_people),
        const VibeSectionLabel('Group'),
        card(_group),
        const SizedBox(height: 24),
      ],
    );
  }
}
