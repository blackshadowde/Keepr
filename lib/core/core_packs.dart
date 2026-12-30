// SPDX-License-Identifier: AGPL-3.0-or-later

// Packs of stickers and small pictures: yours, kept with your account, and a
// group's, set in the group.
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'core_messages.dart' show CoreSticker;

/// One picture of a pack.
class CorePackPicture {
  final String code;
  final Map<String, Object?> _j;
  const CorePackPicture(this.code, this._j);

  String get url => _j['url']! as String;

  static const sticker = 'sticker', emoji = 'emoticon';

  /// Without a word about it, it's for both.
  Set<String> get uses => switch (_j['usage']) {
    final List l when l.isNotEmpty => {...l.whereType<String>()},
    _ => const {sticker, emoji},
  };

  /// Your stickers all sit together; this says which pack one came from.
  String get from {
    final named = _j[CorePack.fromKey] ?? _j['chat.vibe.pack'];
    if (named is String && named.isNotEmpty) return named;
    if (code.startsWith('vibe_')) return 'Vibey';
    if (code.startsWith('love_')) return 'Love';
    return CorePack.unnamed;
  }

  CoreSticker get asSticker {
    final body = _j['body'], info = _j['info'];
    T? of<T>(String key) {
      final v = info is Map ? info[key] : null;
      return v is T ? v : null;
    }

    return CoreSticker(
      body is String && body.isNotEmpty ? body : code,
      url,
      mime: of<String>('mimetype'),
      width: of<int>('w'),
      height: of<int>('h'),
    );
  }
}

/// What goes into a pack: the picture's address and what it is.
typedef CorePackNew = ({
  String code,
  String url,
  String mime,
  int bytes,
  int? width,
  int? height,
  List<String> uses,
  String? from,
});

/// A pack as it's kept. Changing it gives a new one; whatever else is in
/// there, from other apps, stays.
class CorePack {
  static const mineType = 'im.ponies.user_emotes';
  static const groupType = 'im.ponies.room_emotes';

  /// The name for the same thing in newer versions of Matrix.
  static const newGroupType = 'm.room.image_pack';

  /// Groups whose packs you use everywhere.
  static const everywhereType = 'im.ponies.emote_rooms';
  static const newEverywhereType = 'm.image_pack.rooms';
  static const fromKey = 'chat.keepr.pack';
  static const unnamed = 'My stickers';

  final Map<String, Object?> json;
  const CorePack(this.json);

  static Map<String, Object?> _map(Object? v) =>
      v is Map ? Map<String, Object?>.from(v) : {};

  String? get name => switch (_map(json['pack'])['display_name']) {
    final String s when s.trim().isNotEmpty => s,
    _ => null,
  };

  List<CorePackPicture> get all => [
    for (final e in _map(json['images']).entries)
      if (e.value case final Map<String, Object?> j)
        if (j['url'] is String) CorePackPicture(e.key, j),
  ];

  /// The names of the packs in here, in order.
  List<String> get froms => {for (final p in all) p.from}.toList();

  bool has(String code) => _map(json['images']).containsKey(code);

  /// What a code may be: letters, digits, dashes.
  static bool fits(String code) => RegExp(r'^[-\w]{1,100}$').hasMatch(code);

  /// A code from a file's name, or from any words.
  static String codeFrom(String name) {
    final last = name.split(RegExp(r'[/\\]')).last.split('.').first;
    final c = last
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^-\w]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return c.isEmpty
        ? 'sticker'
        : c.length > 40
        ? c.substring(0, 40)
        : c;
  }

  CorePack _with(Map<String, Object?> images) =>
      CorePack({...json, 'images': images});

  CorePack rename(String name) => CorePack({
    ...json,
    'pack': {..._map(json['pack']), 'display_name': name},
  });

  /// Two with the same name: the new one gets a number.
  CorePack add(List<CorePackNew> some) {
    final images = _map(json['images']);
    for (final n in some) {
      var code = n.code;
      for (var i = 2; images.containsKey(code); i++) {
        code = '${n.code}_$i';
      }
      images[code] = {
        'url': n.url,
        'body': code,
        'info': {
          'mimetype': n.mime,
          'size': n.bytes,
          ..._size(n.width, n.height),
        },
        'usage': n.uses,
        fromKey: ?n.from,
      };
    }
    return _with(images);
  }

  /// Stickers are shown up to 256 wide or high.
  static Map<String, int> _size(int? w, int? h) {
    if (w == null || h == null || w <= 0 || h <= 0) return const {};
    int part(int a, int b) => (256 * a / b).round().clamp(1, 256);
    return w > h ? {'w': 256, 'h': part(h, w)} : {'w': part(w, h), 'h': 256};
  }

  CorePack drop(String code) => _with(_map(json['images'])..remove(code));

  /// A picture's new code and uses; it stays in its place.
  CorePack change(String code, {required String to, required Set<String> uses}) {
    if (to != code && has(to)) return this;
    return _with({
      for (final e in _map(json['images']).entries)
        if (e.key != code)
          e.key: e.value
        else
          to: {..._map(e.value), 'usage': uses.toList()},
    });
  }

  /// The pictures in a pack's file: a zip, or a .wastickers one, which
  /// brings its name along.
  static ({String name, List<({String name, Uint8List bytes})> files}) unpack(
    Uint8List data,
    String fileName,
  ) {
    final archive = ZipDecoder().decodeBytes(data);
    var name = fileName.replaceAll(
      RegExp(r'\.(wastickers|zip)$', caseSensitive: false),
      '',
    );
    final webp = <ArchiveFile>[], others = <ArchiveFile>[];
    for (final f in archive.files) {
      final n = f.name.split('/').last.toLowerCase();
      // nothing that unfolds into something huge
      if (!f.isFile || n.startsWith('.') || f.size > _most) continue;
      if (n == 'title.txt' && f.size < 1000) {
        final t = utf8.decode(f.content, allowMalformed: true).trim();
        if (t.isNotEmpty) name = t;
      } else if (n.endsWith('.webp')) {
        webp.add(f);
      } else if (RegExp(r'\.(png|gif|jpe?g)$').hasMatch(n)) {
        others.add(f);
      }
    }
    // in a .wastickers file the .png is only the pack's own small picture
    final all = fileName.toLowerCase().endsWith('.wastickers') && webp.isNotEmpty
        ? webp
        : [...webp, ...others];
    return (
      name: name,
      files: [
        for (final f in all.take(200))
          if (f.content case final Uint8List b when b.isNotEmpty)
            (name: f.name.split('/').last, bytes: b),
      ],
    );
  }

  static const _most = 8 << 20;

  static Uint8List pack(List<({String name, Uint8List bytes})> files) {
    final archive = Archive();
    for (final f in files) {
      archive.addFile(ArchiveFile(f.name, f.bytes.length, f.bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}
