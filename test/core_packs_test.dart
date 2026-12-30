// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/core/core_packs.dart';

void main() {
  CorePackNew one(String code, {int w = 100, int h = 50, String? from}) => (
    code: code,
    url: 'mxc://x/$code',
    mime: 'image/png',
    bytes: 9,
    width: w,
    height: h,
    uses: const ['sticker'],
    from: from,
  );

  test('adding, naming, dropping; what others put in stays', () {
    const start = CorePack({
      'other': 1,
      'images': {
        'old': {'url': 'mxc://x/old', 'extra': true},
        'odd': 5,
      },
    });
    var p = start.add([one('a', from: 'Cats'), one('a', from: 'Cats')]);
    expect(p.all.map((x) => x.code), ['old', 'a', 'a_2']);
    expect(p.froms, [CorePack.unnamed, 'Cats']);
    expect(p.all.first.uses, {'sticker', 'emoticon'});
    expect(p.all[1].uses, {'sticker'});
    expect((p.all[1].asSticker.width, p.all[1].asSticker.height), (256, 128));
    p = p.rename('Mine').change('old', to: 'new', uses: {'emoticon'});
    expect(p.name, 'Mine');
    expect(p.all.map((x) => x.code), ['new', 'a', 'a_2']);
    expect(p.json['other'], 1);
    expect((p.json['images']! as Map)['new'], {
      'url': 'mxc://x/old',
      'extra': true,
      'usage': ['emoticon'],
    });
    // a name that's taken changes nothing
    expect(p.change('a', to: 'new', uses: {}).all.length, 3);
    expect(p.drop('a').all.map((x) => x.code), ['new', 'a_2']);
    // the first one is as it was
    expect(start.all, hasLength(1));
  });

  test('codes', () {
    expect(CorePack.codeFrom('x/My cat (2).png'), 'my_cat_2');
    expect(CorePack.codeFrom('???.png'), 'sticker');
    expect(CorePack.fits('a-b_1'), isTrue);
    expect(CorePack.fits('a b'), isFalse);
  });

  test('a pack goes into a file and comes back', () {
    final b = Uint8List.fromList([1, 2, 3]);
    final zip = CorePack.pack([
      (name: 'a.png', bytes: b),
      (name: 'b.webp', bytes: b),
      (name: 'notes.txt', bytes: b),
      (name: 'title.txt', bytes: Uint8List.fromList('Très'.codeUnits)),
    ]);
    final got = CorePack.unpack(zip, 'cats.zip');
    expect(got.files.map((f) => f.name).toSet(), {'a.png', 'b.webp'});
    expect(got.files.first.bytes, b);
    // there the .png is only the pack's own small picture
    expect(
      CorePack.unpack(zip, 'cats.wastickers').files.map((f) => f.name),
      ['b.webp'],
    );
    expect(
      CorePack.unpack(CorePack.pack([]), 'cats.zip').name,
      'cats',
    );
  });
}
