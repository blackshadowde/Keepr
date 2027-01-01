// SPDX-License-Identifier: AGPL-3.0-or-later

// Your profile on the new engine: picture, name, Keepr ID and status, laid
// out like today's page.
import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/vibe/chat/core_tag_chips.dart';
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_devices.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_portrait.dart';
import 'package:vibe/vibe/vibe_connections.dart' show VibeScrobblersPage;
import 'package:vibe/vibe/vibe_emoji_sheet.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_living_portrait.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_name_style.dart';
import 'package:vibe/vibe/vibe_qr_sign_in.dart';
import 'package:vibe/vibe/vibe_photo_crop.dart';
import 'package:vibe/vibe/vibe_security_ui.dart'
    show VibeButton, vibeFieldDecoration;
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/widgets/qr_code_viewer.dart';

enum _Clear {
  hour('1 hour'),
  today('Today'),
  week('1 week'),
  never("Don't clear");

  final String label;
  const _Clear(this.label);

  DateTime? get at {
    final now = DateTime.now();
    return switch (this) {
      _Clear.hour => now.add(const Duration(hours: 1)),
      _Clear.today => DateTime(now.year, now.month, now.day, 23, 59),
      _Clear.week => now.add(const Duration(days: 7)),
      _Clear.never => null,
    };
  }
}

class CoreMePage extends StatefulWidget {
  final CoreAccount account;

  /// Opens the settings from here; not beside them on a tablet.
  final void Function(BuildContext context)? onSettings;
  const CoreMePage({required this.account, this.onSettings, super.key});

  static void open(
    BuildContext context,
    CoreAccount account, {
    void Function(BuildContext context)? onSettings,
  }) => openCorePage(
    context,
    (_) => CoreMePage(account: account, onSettings: onSettings),
  );

  @override
  State<CoreMePage> createState() => _CoreMePageState();
}

class _CoreMePageState extends State<CoreMePage> {
  final _words = TextEditingController();
  StreamSubscription<void>? _heard;
  CorePerson? _me;
  String _emoji = '';
  _Clear? _clear = _Clear.today;

  /// Only once something was changed here: a status from another device may
  /// still come in before that.
  bool _touched = false, _busy = false, _photo = false, _naming = false;

  CoreAccount get _account => widget.account;

  @override
  void initState() {
    super.initState();
    _words.addListener(_typed);
    _show();
    _heard = _account.statuses.changes.listen((_) {
      if (mounted && !_touched) setState(_show);
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _heard?.cancel();
    _words.dispose();
    super.dispose();
  }

  String _shown = '';
  void _show() {
    final s = _account.statuses.mine;
    // a song from a connection isn't words of yours
    final on = s != null && s.active && s.song == null;
    _emoji = on ? s.emoji : '';
    _shown = on ? s.text : '';
    // when it goes stays as it was until you pick another
    _clear = !on
        ? _Clear.today
        : s.until == null
        ? _Clear.never
        : null;
    _words.text = _shown;
  }

  void _typed() {
    if (_words.text == _shown || _touched || !mounted) return;
    setState(() => _touched = true);
  }

  Future<void> _load() async {
    try {
      final me = await _account.me();
      if (mounted) setState(() => _me = me);
    } catch (_) {
      // no connection: the ID stands in for the name
    }
  }

  String get _name {
    final n = _me?.name?.trim() ?? '';
    return n.isEmpty ? formatDisplayHandle(_account.id) : n;
  }

  Future<void> _rename() async {
    final (plain, had) = VibeNameStyle.split(_me?.name ?? '');
    final pill = had?.pill ?? false;
    var style = had?.withPill(false);
    final words = TextEditingController(text: plain);
    final to = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => StatefulBuilder(
       builder: (ctx, again) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Your name',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: words,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => again(() {}),
                onSubmitted: (v) => Navigator.pop(ctx, v),
                decoration: vibeFieldDecoration(ctx, hint: 'Name'),
              ),
              Center(
                child: VibeNameText(
                  _dressed(words.text, style, pill),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final s in [null, ...VibeNameStyle.presets])
                      _Colour(
                        s,
                        on: s == style,
                        onTap: () => again(() => style = s),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              VibeButton(
                label: 'Save',
                onPressed: () => Navigator.pop(ctx, words.text),
              ),
            ],
          ),
        ),
       ),
      ),
    );
    final name = to?.trim() ?? '';
    if (name.isEmpty || !mounted) return;
    await _call(_dressed(name, style, pill));
  }

  /// The name with its colours; a pill without colours is Keepr blue.
  static String _dressed(String name, VibeNameStyle? style, bool pill) =>
      VibeNameStyle.compose(
        name.trim(),
        pill ? (style ?? const VibeNameStyle(0x5865F2)).withPill(true) : style,
      );

  Future<void> _call(String name) async {
    if (name == _me?.name || _naming) return;
    setState(() => _naming = true);
    if (await coreTry(context, () => _account.rename(name))) await _load();
    if (mounted) setState(() => _naming = false);
  }

  bool get _pill => VibeNameStyle.split(_me?.name ?? '').$2?.pill ?? false;

  void _flipPill() {
    final (plain, style) = VibeNameStyle.split(_me?.name ?? '');
    VibeHaptics.selection();
    unawaited(
      _call(
        _dressed(plain.isEmpty ? _name : plain, style?.withPill(false), !_pill),
      ),
    );
  }

  Future<void> _picture() async {
    final has = _me?.picture?.isNotEmpty ?? false;
    final pick = await showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: VibeCard(
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.camera_alt,
                title: 'Take a photo',
                chevron: false,
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              VibeSettingsRow(
                icon: KeeprIcons.photo,
                title: 'Choose from gallery',
                chevron: false,
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (has)
                VibeSettingsRow(
                  icon: KeeprIcons.delete_outline,
                  title: 'Remove photo',
                  color: Theme.of(ctx).colorScheme.error,
                  chevron: false,
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    Uint8List? data;
    var look = const VibePortraitInfo();
    var type = 'image/jpeg';
    if (pick != 'remove') {
      // as it is, so a moving picture goes on moving
      final file = pick == 'camera'
          ? await ImagePicker().pickImage(
              source: ImageSource.camera,
              imageQuality: 60,
            )
          : (await selectFiles(context, type: FileType.image)).firstOrNull;
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final square = await VibePhotoCrop.square(context, bytes, file.name);
      if (square == null || !mounted) return;
      // Photo or Living portrait
      final to = await VibePortraitPick.show(
        context,
        square.$1,
        living: _look.on,
      );
      if (to == null || !mounted) return;
      look = to;
      data = square.$1;
      type = corePictureKind(data);
    }
    setState(() => _photo = true);
    if (await coreTry(
          context,
          () => _account.setPicture(data, type: type),
        ) &&
        mounted &&
        (look.on || _look.on)) {
      await coreTry(
        context,
        () => _account.statuses.setPortrait(look.toJson()),
      );
    }
    await _load();
    if (mounted) setState(() => _photo = false);
  }

  /// A one-time code for another device; the server wants the password first.
  Future<({Uri link, Duration time})?> _code() async {
    try {
      return await _account.loginCode();
    } on CoreProblem catch (e) {
      if (e.kind != CoreTrouble.needsPassword || !mounted) rethrow;
    }
    ({Uri link, Duration time})? got;
    await CorePasswordPane.ask(
      context,
      button: 'Make a code',
      work: (p) async => got = await _account.loginCode(password: p),
    );
    return got;
  }

  VibePortraitInfo get _look =>
      VibePortraitInfo.fromJson(_account.statuses.mine?.portrait);

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final before = _account.statuses.mine;
    final ok = await coreTry(
      context,
      () => _account.statuses.set(
        text: _words.text,
        emoji: _emoji,
        until: _clear == null ? before?.until : _clear!.at,
      ),
    );
    if (!mounted) return;
    if (ok) VibeHaptics.medium();
    setState(() {
      _busy = false;
      if (ok) {
        _touched = false;
        _show();
      }
    });
  }

  @override
  Widget build(BuildContext context) => VibePortraitTheme(
    // a living portrait keeps your page black
    // (from the first moment, not once the photo is here)
    on: _look.on && (_me == null || (_me?.picture?.isNotEmpty ?? false)),
    child: Builder(builder: _page),
  );

  Widget _page(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return VibeTitledPage(
      title: 'Profile',
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: _photo ? null : _picture,
                      child: CorePortrait(
                        account: _account,
                        url: _me?.picture,
                        waiting: _me == null,
                        name: _name,
                        info: _look,
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: IconButton.filled(
                        tooltip: 'Change photo',
                        style: IconButton.styleFrom(
                          fixedSize: const Size.square(48),
                          side: BorderSide(color: cs.surface, width: 3),
                        ),
                        onPressed: _photo ? null : _picture,
                        icon: _photo
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Icon(KeeprIcons.photo_camera, size: 22),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _rename,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Flexible(
                    child: VibeNameText(
                      _name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(KeeprIcons.edit, size: 18, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _account.id));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Copied')));
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Flexible(
                  child: Text(
                    formatDisplayHandle(_account.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                Icon(KeeprIcons.copy, size: 15, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
        // your real connection
        StreamBuilder<CoreSync>(
          stream: _account.syncs,
          builder: (context, _) {
            final on = _account.sync == CoreSync.online;
            return Text(
              switch (_account.sync) {
                CoreSync.online => 'Online',
                CoreSync.starting => 'Connecting',
                _ => 'Offline',
              },
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: on
                    ? VibeSettingsStyle.ok(context)
                    : cs.onSurfaceVariant,
              ),
            );
          },
        ),
        const VibeSectionLabel('Status'),
        VibeCard(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Emoji',
                        onPressed: () async {
                          final e = await VibeEmojiSheet.pick(context);
                          if (e == null || !mounted) return;
                          setState(() {
                            _emoji = e;
                            _touched = true;
                          });
                        },
                        icon: _emoji.isEmpty
                            ? const Icon(KeeprIcons.add_reaction)
                            : Text(
                                _emoji,
                                style: const TextStyle(fontSize: 22),
                              ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _words,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.sentences,
                          onSubmitted: (_) => _save(),
                          decoration: const InputDecoration(
                            hintText: 'What are you up to?',
                            border: InputBorder.none,
                            counterText: '',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in _Clear.values)
                          ChoiceChip(
                            label: Text(c.label),
                            selected: _clear == c,
                            showCheckmark: false,
                            shape: const StadiumBorder(),
                            onSelected: (_) {
                              VibeHaptics.selection();
                              setState(() {
                                _clear = c;
                                _touched = true;
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_touched || _busy)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: VibeButton(
              label: 'Save status',
              loading: _busy,
              onPressed: _save,
            ),
          )
        else if (_shown.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: VibeButton(
              label: 'Clear status',
              tonal: true,
              onPressed: () {
                _words.clear();
                unawaited(_save());
              },
            ),
          ),
        const SizedBox(height: 12),
        VibeCard(children: [_IdCard(_account.id)]),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: KeeprIcons.badge,
              title: 'Show my name in a pill',
              trailing: Switch(
                value: _pill,
                onChanged: _me == null || _naming ? null : (_) => _flipPill(),
              ),
              onTap: _me == null || _naming ? null : _flipPill,
            ),
            StreamBuilder<void>(
              stream: _account.tags.changes,
              builder: (context, _) {
                final tag = _account.tags.mine;
                return VibeSettingsRow(
                  icon: KeeprIcons.sell,
                  title: 'Group tag',
                  trailing: tag == null
                      ? null
                      : CoreTagChip(account: _account, tag: tag),
                  onTap: () => CoreTagPane.show(context, _account),
                );
              },
            ),
            VibeSettingsRow(
              icon: KeeprIcons.qr_code_2,
              title: 'Sign in on another device',
              onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  builder: (_) => VibeQrShowPage(make: _code),
                ),
              ),
            ),
            VibeSettingsRow(
              icon: KeeprIcons.graphic_eq,
              title: 'Connections',
              onTap: () => VibeScrobblersPage.open(context),
            ),
            if (widget.onSettings case final open?)
              VibeSettingsRow(
                icon: KeeprIcons.settings,
                title: 'Settings',
                onTap: () => open(context),
              ),
          ],
        ),
      ],
    );
  }
}

/// Your Keepr ID: the code right here, with Share and Copy link.
class _IdCard extends StatelessWidget {
  final String id;
  const _IdCard(this.id);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: SizedBox.square(
              dimension: 112,
              child: PrettyQrView.data(
                data: AppConfig.shareLink(id),
                // dark on white, so any phone can read it
                decoration: const PrettyQrDecoration(
                  shape: PrettyQrSmoothSymbol(
                    roundFactor: 1,
                    color: Color(0xFF16181D),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Scan or share to chat with you',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => showQrCodeViewer(context, id),
                      icon: const Icon(KeeprIcons.share, size: 16),
                      label: const Text('Share'),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Copy link',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: AppConfig.shareLink(id)),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Link copied')),
                        );
                      },
                      icon: const Icon(KeeprIcons.link, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the colours a name can have.
class _Colour extends StatelessWidget {
  final VibeNameStyle? style;
  final bool on;
  final VoidCallback onTap;
  const _Colour(this.style, {required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = style;
    return GestureDetector(
      onTap: () {
        VibeHaptics.selection();
        onTap();
      },
      child: Container(
        width: 34,
        height: 34,
        margin: const EdgeInsets.only(right: 10, top: 3, bottom: 3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: s == null ? cs.surfaceContainerHighest : null,
          gradient: s == null
              ? null
              : LinearGradient(
                  colors: [Color(0xFF000000 | s.c1), Color(0xFF000000 | s.c2)],
                ),
          border: Border.all(
            color: on ? cs.onSurface : Colors.transparent,
            width: 3,
          ),
        ),
        child: s == null ? const Icon(KeeprIcons.block, size: 18) : null,
      ),
    );
  }
}
