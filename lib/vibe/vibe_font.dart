// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart';
import 'package:path_provider/path_provider.dart';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// A font you added: its name and its files (one, or one per weight).
class VibeFontChoice {
  final String id, name;
  final List<String> files;
  const VibeFontChoice(this.id, this.name, this.files);

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'files': files};
}

/// The app's font: Keepr's own, or one from a file on the phone.
abstract class VibeFont {
  static const own = 'GoogleSansFlex';

  /// Also in the app: round and quiet.
  static const round = VibeFontChoice('OpenRunde', 'Open Runde', []);
  static const _listKey = 'chat.keepr.fonts';
  static const _pickKey = 'chat.keepr.font';

  /// Bumped when the font changes, so the whole app redraws in it.
  static final changes = ValueNotifier<int>(0);

  static final _loaded = <String>{};
  static String _family = own;

  /// The font to draw with (Keepr's own until yours has loaded).
  static String get family => _family;

  static bool get supported => !kIsWeb;

  static List<VibeFontChoice> get added {
    try {
      final raw = AppSettings.store.getString(_listKey);
      if (raw == null) return const [];
      return [
        for (final m in jsonDecode(raw) as List)
          VibeFontChoice(
            (m as Map)['id'] as String,
            m['name'] as String,
            [for (final f in m['files'] as List) f as String],
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static VibeFontChoice? get picked {
    final id = AppSettings.store.getString(_pickKey);
    if (id == round.id) return round;
    for (final f in added) {
      if (f.id == id) return f;
    }
    return null;
  }

  static Future<Directory> _folder() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/fonts');
    return d.create(recursive: true);
  }

  /// When Keepr starts: your font, if you picked one. If its file is gone or
  /// broken, Keepr's own stays.
  static Future<void> start() async {
    final f = picked;
    if (f == null || !supported) return;
    if (await load(f)) _family = f.id;
  }

  static Future<bool> load(VibeFontChoice f) async {
    if (f.id == round.id || _loaded.contains(f.id)) return true;
    try {
      final folder = await _folder();
      final loader = FontLoader(f.id);
      for (final name in f.files) {
        final bytes = await File('${folder.path}/$name').readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(even(bytes))));
      }
      await loader.load();
      _loaded.add(f.id);
      return true;
    } catch (e, s) {
      Logs().w('Keepr: could not load a font', e, s);
      return false;
    }
  }

  /// [f], or Keepr's own with null.
  static Future<bool> pick(VibeFontChoice? f) async {
    if (f != null && !await load(f)) return false;
    if (f == null) {
      await AppSettings.store.remove(_pickKey);
    } else {
      await AppSettings.store.setString(_pickKey, f.id);
    }
    _family = f?.id ?? own;
    changes.value++;
    return true;
  }

  static Future<void> _saveList(List<VibeFontChoice> list) =>
      AppSettings.store.setString(
        _listKey,
        jsonEncode([for (final f in list) f.toJson()]),
      );

  /// Makes a font sit like Keepr's own: letters as tall, on a line as high.
  /// Fonts differ a lot in both, so an added one used to look too big or too
  /// small, and stood too high or too low in buttons. Only numbers in its
  /// head change; anything unusual is left as it is.
  @visibleForTesting
  static Uint8List even(Uint8List font) {
    // Keepr's own: small letters, above and below the line, per size
    const letters = .522, above = .966, below = .286;
    try {
      final b = Uint8List.fromList(font);
      final d = ByteData.sublistView(b);
      final at = <int, int>{
        for (var i = 0, n = d.getUint16(4); i < n; i++)
          d.getUint32(12 + i * 16): d.getUint32(12 + i * 16 + 8),
      };
      final head = at[0x68656164], hhea = at[0x68686561], os2 = at[0x4F532F32];
      if (head == null || hhea == null) return font;
      var unit = d.getUint16(head + 18);
      final x = os2 != null && d.getUint16(os2) >= 2
          ? d.getInt16(os2 + 86) / unit
          : 0.0;
      // OpenType outlines have a size of their own unless it's the usual one
      final plain = d.getUint32(0) != 0x4F54544F || unit == 1000;
      if (plain && x > .3 && x < .8) {
        unit = (unit / (letters / x).clamp(.88, 1.14)).round();
        d.setUint16(head + 18, unit);
      }
      final up = (above * unit).round(), down = -(below * unit).round();
      d
        ..setInt16(hhea + 4, up)
        ..setInt16(hhea + 6, down)
        ..setInt16(hhea + 8, 0);
      if (os2 != null) {
        d
          ..setInt16(os2 + 68, up)
          ..setInt16(os2 + 70, down)
          ..setInt16(os2 + 72, 0);
      }
      return b;
    } catch (_) {
      return font;
    }
  }

  /// How thick a font file is (400 is regular), or null when it has every
  /// thickness in it.
  static int? _weight(Uint8List b) {
    final d = ByteData.sublistView(b);
    var weight = 400;
    for (var i = 0, n = d.getUint16(4); i < n; i++) {
      final tag = d.getUint32(12 + i * 16);
      if (tag == 0x66766172) return null; // 'fvar'
      if (tag == 0x4F532F32) {
        weight = d.getUint16(d.getUint32(12 + i * 16 + 8) + 4);
      }
    }
    return weight;
  }

  /// [f] has only one thickness: bold words are only drawn fatter then.
  static Future<bool> thin(VibeFontChoice f) async {
    if (f.files.length != 1) return false;
    try {
      final folder = await _folder();
      return _weight(
            await File('${folder.path}/${f.files.single}').readAsBytes(),
          ) !=
          null;
    } catch (_) {
      return false;
    }
  }

  /// Adds one font from [files] (pick a family's Regular and Bold together
  /// and both are used). More files of a font that's already here join it.
  /// Returns what's wrong, or null.
  static Future<String?> add(List<Uint8List> files) async {
    String? name;
    for (final b in files) {
      if (!_isFont(b)) {
        return 'That isn\'t a font Keepr can use. Pick a .ttf or .otf file.';
      }
      name ??= _nameOf(b);
    }
    if (files.isEmpty) return null;
    final folder = await _folder();
    final before = added.where((f) => name != null && f.name == name).firstOrNull;
    if (before != null) {
      final now = {for (final b in files) _weight(b)};
      for (final n in before.files) {
        try {
          final b = await File('${folder.path}/$n').readAsBytes();
          // the same thickness again takes its place
          if (!now.contains(_weight(b))) files = [...files, b];
        } catch (_) {}
      }
    }
    final id = 'own${DateTime.now().millisecondsSinceEpoch}';
    final saved = <String>[];
    for (var i = 0; i < files.length; i++) {
      final file = '$id-$i.font';
      await File('${folder.path}/$file').writeAsBytes(files[i]);
      saved.add(file);
    }
    final f = VibeFontChoice(id, name ?? 'Your font', saved);
    if (!await load(f)) {
      await _delete(f);
      return 'Keepr couldn\'t open that font. The file may be damaged.';
    }
    await _saveList([
      for (final x in added)
        if (x.id != before?.id) x,
      f,
    ]);
    await pick(f);
    if (before != null) await _delete(before);
    return null;
  }

  static Future<void> remove(VibeFontChoice f) async {
    if (picked?.id == f.id) await pick(null);
    await _saveList([
      for (final x in added)
        if (x.id != f.id) x,
    ]);
    await _delete(f);
  }

  static Future<void> _delete(VibeFontChoice f) async {
    try {
      final folder = await _folder();
      for (final name in f.files) {
        final file = File('${folder.path}/$name');
        if (await file.exists()) await file.delete();
      }
    } catch (_) {}
  }

  static bool _isFont(Uint8List b) {
    if (b.length < 1000) return false;
    final tag = ByteData.sublistView(b, 0, 4).getUint32(0);
    // TrueType, OpenType, and old Apple TrueType
    return tag == 0x00010000 || tag == 0x4F54544F || tag == 0x74727565;
  }

  /// The font's own name, from its name table.
  static String? _nameOf(Uint8List b) {
    try {
      final d = ByteData.sublistView(b);
      final tables = d.getUint16(4);
      for (var i = 0; i < tables; i++) {
        final at = 12 + i * 16;
        if (d.getUint32(at) != 0x6E616D65) continue; // 'name'
        final start = d.getUint32(at + 8);
        final count = d.getUint16(start + 2);
        final text = start + d.getUint16(start + 4);
        String? found;
        for (var n = 0; n < count; n++) {
          final r = start + 6 + n * 12;
          final id = d.getUint16(r + 6);
          // 16 is the family's full name, 1 the plain one; Windows entries
          if (d.getUint16(r) != 3 || (id != 1 && id != 16)) continue;
          final len = d.getUint16(r + 8), off = text + d.getUint16(r + 10);
          final name = String.fromCharCodes([
            for (var c = 0; c + 1 < len; c += 2) d.getUint16(off + c),
          ]).trim();
          if (name.isEmpty) continue;
          if (id == 16) return name;
          found ??= name;
        }
        return found;
      }
    } catch (_) {}
    return null;
  }

  /// Settings > Customisation > Font.
  static Future<void> open(BuildContext context) => showVibeSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: VibeSettingsStyle.page(context),
    builder: (_) => const _FontSheet(),
  );
}

class _FontSheet extends StatefulWidget {
  const _FontSheet();

  @override
  State<_FontSheet> createState() => _FontSheetState();
}

class _FontSheetState extends State<_FontSheet> {
  bool _busy = false;
  String? _problem;
  bool _thin = false;

  /// Says so when the font in use would look better with its bold file.
  Future<void> _look() async {
    final f = VibeFont.picked;
    final thin = f != null && await VibeFont.thin(f);
    if (mounted && thin != _thin) setState(() => _thin = thin);
  }

  @override
  void initState() {
    super.initState();
    unawaited(_look());
    // each one written in itself
    Future.wait([for (final f in VibeFont.added) VibeFont.load(f)]).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _add() async {
    final files = await selectFiles(
      context,
      type: FileType.any,
      allowMultiple: true,
    );
    if (files.isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      problem = await VibeFont.add([
        for (final f in files.take(12)) await f.readAsBytes(),
      ]);
    } catch (e, s) {
      Logs().w('Keepr: could not add a font', e, s);
      problem = 'Keepr couldn\'t read that file.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
    unawaited(_look());
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = VibeSettingsStyle.text(context);
    final now = VibeFont.picked?.id;
    Widget row(VibeFontChoice? f) {
      final on = now == f?.id;
      return InkWell(
        onTap: () async {
          VibeHaptics.selection();
          final ok = await VibeFont.pick(f);
          if (!mounted) return;
          setState(
            () => _problem = ok ? null : 'The file for that font is gone.',
          );
          unawaited(_look());
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    f?.name ?? 'Google Sans Flex',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: f?.id ?? VibeFont.own,
                      fontFamilyFallback: const [VibeFont.own],
                      fontSize: 18,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                      color: text,
                    ),
                  ),
                ),
                if (on)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(Icons.check_rounded, color: cs.primary),
                  ),
                if (f != null && f.id != VibeFont.round.id)
                  IconButton(
                    tooltip: 'Remove ${f.name}',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      await VibeFont.remove(f);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
              child: Text(
                'Font',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: text,
                ),
              ),
            ),
            VibeCard(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                row(null),
                row(VibeFont.round),
                for (final f in VibeFont.added) row(f),
              ],
            ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 12, 32, 0),
                child: Text(_problem!, style: TextStyle(color: cs.error)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy ? null : _add,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_rounded),
                label: const Text('Add a font file'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 12, 32, 0),
              child: Text(
                _thin
                    ? '${VibeFont.picked?.name} has one thickness. Add its '
                          'Medium and Bold files too: they join it, and titles '
                          'look right.'
                    : '.ttf or .otf. Pick the Regular, Medium and Bold files '
                          'together.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: VibeSettingsStyle.text2(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
