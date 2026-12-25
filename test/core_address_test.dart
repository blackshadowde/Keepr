// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import 'package:vibe/vibe/home/core_start.dart';

void main() {
  test('invites are understood', () {
    void leads(String raw, String? id, [List<String> servers = const []]) {
      final got = coreAddress(raw);
      expect(got?.id, id, reason: raw);
      if (id != null) expect(got!.servers, servers, reason: raw);
    }

    leads('#keepr:matrix.org', '#keepr:matrix.org');
    leads(' https://matrix.to/#/#keepr:matrix.org ', '#keepr:matrix.org');
    leads('https://matrix.to/#/%23keepr%3Amatrix.org', '#keepr:matrix.org');
    leads(
      'https://matrix.to/#/!abc:one.org?via=one.org&via=two.org',
      '!abc:one.org',
      ['one.org', 'two.org'],
    );
    leads('!GaXDL8r9Osiy7K1Veyzp9yuUf9DlsakUy5DIjSv5Fuk',
        '!GaXDL8r9Osiy7K1Veyzp9yuUf9DlsakUy5DIjSv5Fuk');
    leads('https://get-keepr.github.io/chat.html#@anna:one.org', '@anna:one.org');
    leads('https://get-keepr.github.io/u/rahul', '@rahul:unredacted.org');
    leads('hello there', null);
    leads('https://example.org/', null);
    leads('', null);
  });
}
