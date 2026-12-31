// SPDX-License-Identifier: AGPL-3.0-or-later

// Stickers and emoji on the new engine: your own, or a group's packs. Every
// change is kept at once.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart' show CoreSticker;
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/vibe/home/core_devices.dart' show corePane;
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/vibe/vibe_emoji_pack.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_stickers.dart';
import 'package:vibe/vibe/vibe_text_sticker.dart';

typedef CoreTrayPack = ({String name, List<CoreSticker> all});

/// What the sticker tray shows.
abstract final class CoreTray {
  static Set<String> hidden() => AppSettings.vibeHiddenStickerPacks.value
      .split('\n')
      .where((s) => s.isNotEmpty)
      .toSet();

  static Future<void> setShown(String pack, bool shown) {
    final h = hidden();
    shown ? h.remove(pack) : h.add(pack);
    return AppSettings.vibeHiddenStickerPacks.setItem(h.join('\n'));
  }

  static List<CoreSticker> _stickers(Iterable<CorePackPicture> some) => [
    for (final p in some)
      if (p.uses.contains(CorePackPicture.sticker)) p.asSticker,
  ];

  /// Yours, pack by pack, without the hidden ones.
  static List<CoreTrayPack> mine(CorePack pack) {
    final off = hidden();
    return [
      for (final from in pack.froms)
        if (!off.contains(from))
          if (_stickers(pack.all.where((p) => p.from == from)) case final all
              when all.isNotEmpty)
            (name: from, all: all),
    ];
  }

  /// This chat's packs, then those of other groups that you use everywhere.
  static Future<List<CoreTrayPack>> groups(
    CoreAccount account,
    String chat,
  ) async => [
    for (final p in await _groups(account, chat))
      if (_stickers(p.all) case final all when all.isNotEmpty)
        (name: p.name ?? 'Stickers', all: all),
  ];

  /// What ":name:" may stand for here: yours first, then the groups'.
  static Future<List<CorePackPicture>> emoji(
    CoreAccount account,
    String chat,
  ) async {
    final by = <String, CorePackPicture>{};
    for (final pack in [
      CorePack(await account.kept(CorePack.mineType) ?? const {}),
      ...await _groups(account, chat),
    ]) {
      for (final p in pack.all) {
        if (p.uses.contains(CorePackPicture.emoji)) {
          by.putIfAbsent(p.code, () => p);
        }
      }
    }
    return by.values.toList();
  }

  static Future<List<CorePack>> _groups(CoreAccount account, String chat) async {
    final wanted = <String, Set<String>?>{chat: null};
    for (final type in const [
      CorePack.everywhereType,
      CorePack.newEverywhereType,
    ]) {
      final rooms = (await account.kept(type))?['rooms'];
      if (rooms is! Map) continue;
      for (final MapEntry(key: room, value: keys) in rooms.entries) {
        if (room is! String || room == chat || keys is! Map) continue;
        (wanted[room] ??= {})!.addAll(keys.keys.cast<String>());
      }
    }
    final out = <CorePack>[];
    for (final MapEntry(key: room, value: keys) in wanted.entries) {
      try {
        for (final e in (await account.packs(room)).entries) {
          if (keys != null && !keys.contains(e.key)) continue;
          out.add(e.value.pack);
        }
      } catch (_) {
        // a group you've left
      }
    }
    return out;
  }
}

class CorePacksPage extends StatefulWidget {
  final CoreAccount account;

  /// A group's packs; yours without one.
  final String? chat;
  const CorePacksPage({required this.account, this.chat, super.key});

  static void open(BuildContext context, CoreAccount account, {String? chat}) =>
      openCorePage(context, (_) => CorePacksPage(account: account, chat: chat));

  @override
  State<CorePacksPage> createState() => _CorePacksPageState();
}

class _CorePacksPageState extends State<CorePacksPage> {
  CoreAccount get _account => widget.account;
  String? get _chat => widget.chat;

  /// By key; yours has only one.
  Map<String, CorePack>? _packs;
  String _key = '';

  /// The name each is kept under.
  final _types = <String, String>{};
  bool _may = false;
  Map<String, Object?> _everywhere = const {};
  Object? _wrong;

  /// What's being done now, and how far it is.
  String? _doing;

  CorePack get _pack => _packs?[_key] ?? const CorePack({});

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final chat = _chat;
    try {
      final Map<String, CorePack> packs;
      var may = true;
      if (chat == null) {
        packs = {'': CorePack(await _account.kept(CorePack.mineType) ?? {})};
      } else {
        final all = await _account.packs(chat);
        packs = {for (final e in all.entries) e.key: e.value.pack};
        for (final e in all.entries) {
          _types[e.key] = e.value.type;
        }
        may = (await _account.laws(chat)).may(CorePack.groupType);
        _everywhere = await _account.kept(CorePack.everywhereType) ?? const {};
      }
      if (!mounted) return;
      setState(() {
        _wrong = null;
        _packs = packs;
        _may = may;
        if (!packs.containsKey(_key)) _key = packs.keys.firstOrNull ?? '';
      });
    } catch (e) {
      if (mounted) setState(() => _wrong = e);
    }
  }

  Future<void> _keep(CorePack next) async {
    final chat = _chat;
    chat == null
        ? await _account.keep(CorePack.mineType, next.json)
        : await _account.setState(
            chat,
            _types[_key] ?? CorePack.groupType,
            next.json,
            key: _key,
          );
    if (mounted) setState(() => _packs = {...?_packs, _key: next});
  }

  /// One thing at a time: a second change would start from the old pack.
  Future<bool> _do(String what, Future<void> Function() work) async {
    if (_doing != null) return false;
    setState(() => _doing = what);
    final ok = await coreTry(context, work);
    if (mounted) setState(() => _doing = null);
    return ok;
  }

  Future<void> _add(
    List<({String name, Uint8List bytes})> files, {
    String? from,
    List<String> uses = const [CorePackPicture.sticker],
  }) async {
    final some = <CorePackNew>[];
    Object? bad;
    for (final (i, f) in files.indexed) {
      if (!mounted) return;
      setState(() => _doing = 'Adding ${i + 1} of ${files.length}');
      final ({Uint8List bytes, String mime, int width, int height}) p;
      try {
        p = await _fit(f.bytes);
      } catch (e) {
        // not a picture; the others still go in
        bad = e;
        continue;
      }
      some.add((
        code: CorePack.codeFrom(f.name),
        url: await _account.upload(p.bytes, p.mime),
        mime: p.mime,
        bytes: p.bytes.length,
        width: p.width,
        height: p.height,
        uses: uses,
        from: from,
      ));
    }
    if (some.isEmpty) throw bad ?? StateError('No pictures in there');
    await _keep(_pack.add(some));
  }

  /// A sticker is small: a large still picture is made smaller first. Moving
  /// ones stay as they are.
  static Future<({Uint8List bytes, String mime, int width, int height})> _fit(
    Uint8List bytes,
  ) async {
    const most = 512;
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final about = await ui.ImageDescriptor.encoded(buffer);
    final w = about.width, h = about.height;
    ui.Codec? codec;
    try {
      codec = await about.instantiateCodec();
      if (codec.frameCount > 1 || math.max(w, h) <= most) {
        return (
          bytes: bytes,
          mime: corePictureKind(bytes),
          width: w,
          height: h,
        );
      }
      codec.dispose();
      codec = await about.instantiateCodec(
        targetWidth: w >= h ? most : null,
        targetHeight: w >= h ? null : most,
      );
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final size = (image.width, image.height);
      image.dispose();
      return (
        bytes: png!.buffer.asUint8List(),
        mime: 'image/png',
        width: size.$1,
        height: size.$2,
      );
    } finally {
      codec?.dispose();
      about.dispose();
      buffer.dispose();
    }
  }

  Future<void> _create() async {
    final files = await selectFiles(
      context,
      type: FileType.image,
      allowMultiple: true,
    );
    if (files.isEmpty || !mounted) return;
    await _do('Adding', () async {
      await _add([
        for (final f in files) (name: f.name, bytes: await f.readAsBytes()),
      ]);
    });
  }

  Future<void> _import() async {
    final file = (await selectFiles(context, type: FileType.any)).firstOrNull;
    if (file == null || !mounted) return;
    var name = '', n = 0;
    final ok = await _do('Opening', () async {
      final got = CorePack.unpack(await file.readAsBytes(), file.name);
      if (got.files.isEmpty) throw StateError('No pictures in there');
      final had = _pack.all.length;
      await _add(got.files, from: _chat == null ? got.name : null);
      name = got.name;
      n = _pack.all.length - had;
    });
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$n from "$name" added')),
    );
  }

  Future<void> _link() async {
    final words = await _ask('Sticker.ly link', '', 'Import');
    if (words == null || words.isEmpty || !mounted) return;
    final link = VibeStickers.stickerLink(words);
    if (link == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("That isn't a Sticker.ly pack link")),
      );
      return;
    }
    await _do('Opening', () async {
      final (title, files) = await VibeStickers.fromLink(link);
      await _add([
        for (final (name, bytes) in files) (name: name, bytes: bytes),
      ], from: _chat == null ? title : null);
    });
  }

  Future<void> _export() => _do('Saving', () async {
    final files = <({String name, Uint8List bytes})>[];
    for (final p in _pack.all) {
      final bytes = await _account.whole(p.url);
      final kind = corePictureKind(bytes).split('/').last;
      files.add((
        name: '${p.code}.${kind == 'jpeg' ? 'jpg' : kind}',
        bytes: bytes,
      ));
    }
    await FilePicker.saveFile(
      fileName: '${CorePack.codeFrom(_pack.name ?? 'stickers')}.zip',
      bytes: CorePack.pack(files),
    );
  });

  Future<void> _keepr(
    Map<String, void Function(Canvas, double)> pack,
    String from,
  ) => _do('Drawing', () async {
    final files = <({String name, Uint8List bytes})>[];
    for (final e in pack.entries) {
      files.add((name: e.key, bytes: await VibeEmojiPack.gif(e.value)));
    }
    await _add(
      files,
      from: from,
      uses: const [CorePackPicture.emoji, CorePackPicture.sticker],
    );
  });

  Future<void> _telugu() => _do('Drawing', () async {
    await _add([
      for (final (name, bytes) in await VibeTeluguPack.draw())
        (name: name, bytes: bytes),
    ], from: VibeTeluguPack.name);
  });

  Future<String?> _ask(String title, String now, String yes) {
    final field = TextEditingController(text: now);
    return showVibeDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(title),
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
            child: Text(yes),
          ),
        ],
      ),
    ).whenComplete(
      // the closing pane still shows it for a moment
      () => Future<void>.delayed(const Duration(seconds: 1), field.dispose),
    );
  }

  Future<void> _newPack() async {
    final name = await _ask('New pack', '', 'Create');
    if (name == null || name.isEmpty || !mounted) return;
    final key = CorePack.codeFrom(name);
    if (_packs?.containsKey(key) ?? false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("There's a pack with that name")),
      );
      return;
    }
    final before = _key;
    _key = key;
    if (!await _do(
      'Creating',
      () => _keep(const CorePack({'images': <String, Object?>{}}).rename(name)),
    )) {
      if (mounted) setState(() => _key = before);
    }
  }

  Future<void> _rename() async {
    final name = await _ask('Pack name', _pack.name ?? '', 'Save');
    if (name == null || name.isEmpty || name == _pack.name || !mounted) return;
    await _do('Saving', () => _keep(_pack.rename(name)));
  }

  static Map<String, Object?> _map(Object? v) =>
      v is Map ? Map<String, Object?>.from(v) : {};

  bool get _isEverywhere =>
      _map(_map(_everywhere['rooms'])[_chat]).containsKey(_key);

  Future<void> _setEverywhere(bool on) => _do('Saving', () async {
    final now = await _account.kept(CorePack.everywhereType) ?? {};
    final rooms = _map(now['rooms']);
    final here = _map(rooms[_chat]);
    on ? here[_key] = <String, Object?>{} : here.remove(_key);
    here.isEmpty ? rooms.remove(_chat) : rooms[_chat!] = here;
    final next = {...now, 'rooms': rooms};
    await _account.keep(CorePack.everywhereType, next);
    _everywhere = next;
  });

  Future<void> _one(CorePackPicture p) async {
    final got = await corePane<({bool drop, String to, Set<String> uses})>(
      context,
      (_) => _Picture(account: _account, pack: _pack, picture: p),
    );
    if (got == null || !mounted) return;
    await _do(
      'Saving',
      () => _keep(
        got.drop
            ? _pack.drop(p.code)
            : _pack.change(p.code, to: got.to, uses: got.uses),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final packs = _packs;
    final wrong = _wrong;
    final mine = _chat == null;
    final all = _pack.all;
    final busy = _doing != null;
    Widget row(IconData icon, String title, VoidCallback onTap) =>
        VibeSettingsRow(
          icon: icon,
          title: title,
          chevron: false,
          onTap: busy ? null : onTap,
        );
    return VibeTitledPage(
      title: 'Stickers and emoji',
      children: [
        if (packs == null)
          Padding(
            padding: const EdgeInsets.all(40),
            child: Center(
              child: wrong == null
                  ? const CircularProgressIndicator.adaptive()
                  : Column(
                      children: [
                        Text(coreSay(wrong, chat: true)),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
            ),
          )
        else ...[
          if (!mine && (_may || packs.length > 1))
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (_may)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        tooltip: 'New pack',
                        label: const Icon(KeeprIcons.add, size: 20),
                        onPressed: busy ? null : _newPack,
                      ),
                    ),
                  for (final e in packs.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(
                          e.value.name ?? (e.key.isEmpty ? 'Default' : e.key),
                        ),
                        selected: _key == e.key,
                        showCheckmark: false,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => _key = e.key),
                      ),
                    ),
                ],
              ),
            ),
          // a group's first pack is made with its name
          if (_may && (mine || packs.isNotEmpty))
            VibeCard(
              children: [
                row(KeeprIcons.add_photo_alternate, 'Add pictures', _create),
                row(KeeprIcons.folder_zip, 'Import a pack', _import),
                row(KeeprIcons.link, 'Import from a link', _link),
                if (all.isNotEmpty)
                  row(KeeprIcons.download, 'Save as a file', _export),
                if (!mine) row(KeeprIcons.edit, 'Pack name', _rename),
              ],
            )
          else if (all.isNotEmpty)
            VibeCard(
              children: [
                row(KeeprIcons.download, 'Save as a file', _export),
              ],
            ),
          if (!mine && all.isNotEmpty)
            VibeCard(
              children: [
                VibeSwitchRow(
                  icon: KeeprIcons.public,
                  title: 'Use in all chats',
                  value: _isEverywhere,
                  onChanged: busy ? null : _setEverywhere,
                ),
              ],
            ),
          if (mine) ..._keeprs(row),
          if (mine && _pack.froms.length > 1) ...[
            const VibeSectionLabel('Shown in the sticker tray'),
            VibeCard(
              children: [
                for (final from in _pack.froms)
                  VibeSwitchRow(
                    icon: KeeprIcons.sticky_note_2,
                    title: from,
                    value: !CoreTray.hidden().contains(from),
                    onChanged: (v) async {
                      await CoreTray.setShown(from, v);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ],
          if (_doing case final doing?)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 14,
                children: [
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  Text(doing),
                ],
              ),
            ),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No stickers here yet',
                  style: TextStyle(color: VibeSettingsStyle.text2(context)),
                ),
              ),
            )
          else ...[
            const VibeSectionLabel('In this pack'),
            _grid(all),
          ],
        ],
      ],
    );
  }

  List<Widget> _keeprs(
    Widget Function(IconData, String, VoidCallback) row,
  ) {
    final some = [
      if (!_pack.has(VibeEmojiPack.emotes.keys.first))
        row(
          KeeprIcons.auto_awesome,
          'Keepr animated emoji',
          () => _keepr(VibeEmojiPack.emotes, 'Vibey'),
        ),
      if (!_pack.has(VibeEmojiPack.lovePack.keys.first))
        row(
          KeeprIcons.favorite,
          'Keepr love pack',
          () => _keepr(VibeEmojiPack.lovePack, 'Love'),
        ),
      if (!_pack.froms.contains(VibeTeluguPack.name))
        row(KeeprIcons.translate, 'Keepr Telugu stickers', _telugu),
    ];
    return some.isEmpty
        ? const []
        : [const VibeSectionLabel('Add from Keepr'), VibeCard(children: some)];
  }

  Widget _grid(List<CorePackPicture> all) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 92,
      mainAxisSpacing: 12,
      crossAxisSpacing: 8,
      childAspectRatio: .72,
    ),
    itemCount: all.length,
    itemBuilder: (context, i) {
      final p = all[i];
      return InkWell(
        key: ValueKey(p.code),
        borderRadius: BorderRadius.circular(20),
        onTap: _may && _doing == null ? () => _one(p) : null,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: CoreMxcPicture(
                  key: ValueKey(p.url),
                  account: _account,
                  url: p.url,
                  size: 52,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              p.code,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// One picture's pane: its name, where it shows, delete.
class _Picture extends StatefulWidget {
  final CoreAccount account;
  final CorePack pack;
  final CorePackPicture picture;
  const _Picture({
    required this.account,
    required this.pack,
    required this.picture,
  });

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  late final _code = TextEditingController(text: widget.picture.code);
  late final _uses = {...widget.picture.uses};
  String? _wrong;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _save() {
    final to = _code.text.trim().replaceAll(' ', '-');
    final wrong = !CorePack.fits(to)
        ? 'Only letters, digits, - and _'
        : to != widget.picture.code && widget.pack.has(to)
        ? 'Another one has this name'
        : null;
    if (wrong != null) return setState(() => _wrong = wrong);
    Navigator.pop(context, (drop: false, to: to, uses: _uses));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget chip(String use, String label) => FilterChip(
      label: Text(label),
      selected: _uses.contains(use),
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: cs.surfaceContainerHigh,
      selectedColor: cs.primaryContainer,
      // it has to show somewhere
      onSelected: (on) => setState(() {
        on
            ? _uses.add(use)
            : _uses.length > 1
            ? _uses.remove(use)
            : null;
      }),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 14,
          children: [
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(22),
              ),
              child: CoreMxcPicture(
                account: widget.account,
                url: widget.picture.url,
                size: 56,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _code,
                autocorrect: false,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: 'Name',
                  errorText: _wrong,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            chip(CorePackPicture.sticker, 'Sticker'),
            chip(CorePackPicture.emoji, 'Emoji'),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: cs.errorContainer,
                  foregroundColor: cs.onErrorContainer,
                ),
                onPressed: () => Navigator.pop(context, (
                  drop: true,
                  to: widget.picture.code,
                  uses: _uses,
                )),
                child: const Text('Delete'),
              ),
            ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _save,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
