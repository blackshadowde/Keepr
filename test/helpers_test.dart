// SPDX-License-Identifier: AGPL-3.0-or-later

// The small shared helpers give what they always gave: colours, sizes and
// keys people know must not change.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/utils/account_config.dart';
import 'package:vibe/utils/beautify_string_extension.dart';
import 'package:vibe/utils/size_string.dart';
import 'package:vibe/utils/string_color.dart';

void main() {
  test('sizes', () {
    expect(0.sizeString, '0 Bytes');
    expect(999.sizeString, '999 Bytes');
    expect(1000.sizeString, '1.0 KB');
    expect(4240000.sizeString, '4.2 MB');
    expect(2500000000.sizeString, '2.5 GB');
    expect(5000000000000.sizeString, '5000.0 GB');
  });

  test('keys in groups of four', () {
    expect('abcdefghij'.beautifiedOneLine, 'abcd efgh ij');
    expect('abcdefgh'.beautified, 'abcd efgh ');
    expect(
      'aaaabbbbccccddddeeeeff'.beautified,
      'aaaa bbbb cccc dddd \neeee ff',
    );
    expect('aaaabbbbccccdddd'.beautified, 'aaaa bbbb cccc dddd \n');
  });

  test("a person's colour stays theirs", () {
    for (final id in ['@leo:unredacted.org', '@meera:matrix.org', '']) {
      final sum = id.codeUnits.fold(0, (a, b) => a + b);
      final seed = HSLColor.fromAHSL(.75, (sum % 12) * 25.5, 1, .3).toColor();
      expect(
        id.colorScheme.primary,
        ColorScheme.fromSeed(
          seedColor: seed,
          dynamicSchemeVariant: DynamicSchemeVariant.rainbow,
        ).primary,
      );
      expect(id.darkColorScheme.brightness, Brightness.dark);
    }
  });

  test('the wallpaper kept with the account', () {
    final c = ApplicationAccountConfig.fromJson({
      'wallpaper_url': 'mxc://x.org/a',
      'wallpaper_opacity': .4,
      'wallpaper_blur': 3,
    });
    expect(c.wallpaperUrl, Uri.parse('mxc://x.org/a'));
    expect((c.wallpaperOpacity, c.wallpaperBlur), (.4, 3));
    expect(ApplicationAccountConfig.fromJson(c.toJson()).wallpaperBlur, 3);
    expect(ApplicationAccountConfig.fromJson({}).wallpaperOpacity, 1);
    expect(
      ApplicationAccountConfig.fromJson({'wallpaper_opacity': 7})
          .wallpaperOpacity,
      1,
    );
  });
}
