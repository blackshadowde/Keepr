// SPDX-License-Identifier: AGPL-3.0-or-later

// Turns what you type into what's sent: formatting and mentions.
// ignore: implementation_imports
import 'package:matrix/src/utils/markdown.dart' show markdown;

import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';

abstract class CoreWrite {
  /// How [p] is written in the text box: `@Name`, `@[Two names]`, or the
  /// whole id when the name can't be told apart from someone else's.
  static String mention(CorePerson p, List<CorePerson> all) {
    final n = p.name;
    if (n == null ||
        n.isEmpty ||
        RegExp(r'[\[\]:]').hasMatch(n) ||
        all.any((o) => o.id != p.id && o.name == n)) {
      return p.id;
    }
    return RegExp(r'^\w+$').hasMatch(n) ? '@$n' : '@[$n]';
  }

  /// The words, their formatting when they have any, and who's mentioned.
  static CoreWriting read(
    String text,
    List<CorePerson> people, {
    bool emote = false,

    /// Pack emoji by name: ":name:" becomes the picture.
    Map<String, String> emoji = const {},
    Map<String, Object?> extra = const {},
  }) {
    final by = {for (final p in people) mention(p, people): p.id};
    final html = markdown(
      text,
      getMention: (m) => by[m],
      getEmotePacks: () => {'': emoji},
      enableLatex: false,
    );
    // nothing in it but the words themselves: sent plain
    final plain = _words(html.replaceAll(RegExp(r'<br ?/>\n?'), '\n')) == text;
    final named = <String>{
      for (final m in RegExp(
        r'(?:^|\s)(@\[[^\]\n]+\]|@[^\s:]+:[^\s,;!?]+|@\w+)',
      ).allMatches(text))
        ?by[m[1]] ??
            (people.any((p) => p.id == m[1]) ? m[1] : null),
    };
    return CoreWriting(
      html: plain ? null : html,
      people: named.toList(),
      room: RegExp(r'(?:^|\s)@room\b').hasMatch(text),
      emote: emote,
      extra: extra,
    );
  }

  static String _words(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}
