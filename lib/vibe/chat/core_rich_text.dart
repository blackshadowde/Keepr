// SPDX-License-Identifier: AGPL-3.0-or-later

// A message's words with their formatting, on the new engine.
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/utils/url_launcher.dart';
import 'package:vibe/vibe/home/core_home.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/home/core_start.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/vibe/vibe_channel_icon.dart';
import 'package:vibe/vibe/vibe_links.dart';

/// The person or chat a link is for. Another website's link is never one,
/// whatever it has in it.
({String id, List<String> servers})? coreLinkTo(String url) {
  final u = Uri.tryParse(url);
  if (u != null &&
      {'http', 'https'}.contains(u.scheme) &&
      !{'matrix.to', 'get-keepr.github.io'}.contains(u.host.toLowerCase())) {
    return null;
  }
  return coreAddress(url);
}

/// Opens a link. People, groups and spaces open in Keepr on this account;
/// anything else goes the usual way (asking first when it looks odd).
Future<void> coreOpenLink(
  BuildContext context,
  CoreAccount account,
  String url, [
  String? words,
]) async {
  final to = coreLinkTo(url);
  if (to == null) return UrlLauncher(context, url, words).launchUrl();
  await coreTry(context, () async {
    if (to.id.startsWith('@')) {
      if (to.id == account.id) return;
      final id = await account.chatWith(to.id);
      if (context.mounted) await openCoreChatId(context, account, id);
      return;
    }
    // one of yours already: no need to join
    final mine = account.chats.all.where((c) => c.id == to.id).firstOrNull;
    if (mine != null) return openCoreChat(context, account, mine);
    final got = await account.join(to.id, to.servers);
    if (context.mounted) {
      await openCoreChatId(context, account, got.id, space: got.space);
    }
  });
}

final _emoji = RegExp(
  r'\p{Extended_Pictographic}|\p{Regional_Indicator}',
  unicode: true,
);

/// Only emoji in it: shown without a card.
bool coreOnlyEmoji(String text) => VibeBigEmoji.read(text) != null;

class CoreRichText extends StatelessWidget {
  final CoreAccount account;

  /// The formatted words, or null for plain [text].
  final String? formatted;
  final String text;

  /// "* Anna waves": who does it.
  final String? doer;
  final double size;
  final Color color;
  final Color link;
  const CoreRichText({
    required this.account,
    required this.text,
    required this.size,
    required this.color,
    required this.link,
    this.formatted,
    this.doer,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final out = _Writer(context, this);
    final who = doer;
    if (who != null) out.add(TextSpan(text: '* $who '));
    final f = formatted;
    if (f == null) {
      out.words(text, const TextStyle());
    } else {
      out.children(
        html.parseFragment(f).nodes,
        const TextStyle(),
        depth: 0,
      );
    }
    return Text.rich(
      TextSpan(children: out.spans),
      style: TextStyle(fontSize: size, color: color),
      selectionColor: color.withAlpha(128),
    );
  }
}

/// Writes the parts one after another and knows whether a line has begun,
/// so blocks start on their own line without empty ones.
class _Writer {
  final BuildContext context;
  final CoreRichText w;
  final List<InlineSpan> spans = [];
  bool _began = false;
  int _breaks = 0;
  int _moving = 0;
  _Writer(this.context, this.w);

  void add(InlineSpan s) {
    if (_breaks > 0 && _began) spans.add(TextSpan(text: '\n' * _breaks));
    _breaks = 0;
    _began = true;
    spans.add(s);
  }

  /// The next part starts [n] lines further down (1: a new line, 2: a gap).
  void down(int n) {
    if (_began && n > _breaks) _breaks = n;
  }

  TextStyle get _linkStyle => TextStyle(
    color: w.link,
    decoration: TextDecoration.underline,
    decorationColor: w.link,
  );

  /// Plain words: links, numbers to tap, moving emoji.
  void words(String text, TextStyle style) {
    if (text.isEmpty) return;
    void plain(String t) => add(
      TextSpan(
        style: style,
        children: [
          VibeLinks.span(
            text: t,
            linkStyle: _linkStyle,
            onOpen: (l) => coreOpenLink(context, w.account, l.url),
          ),
        ],
      ),
    );
    if (!_emoji.hasMatch(text)) return plain(text);
    final buffer = StringBuffer();
    for (final c in text.characters) {
      if (_moving < 40 && _emoji.hasMatch(c)) {
        _moving++;
        if (buffer.isNotEmpty) plain(buffer.toString());
        buffer.clear();
        add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: VibeAnimatedEmoji(c, size: w.size * 1.3),
          ),
        );
      } else {
        buffer.write(c);
      }
    }
    if (buffer.isNotEmpty) plain(buffer.toString());
  }

  void children(
    List<dom.Node> nodes,
    TextStyle style, {
    required int depth,
    bool keepSpaces = false,
  }) {
    // a message made to be endlessly nested stops here
    if (depth > 60) return;
    for (final n in nodes) {
      if (n is dom.Text) {
        var t = n.text;
        if (!keepSpaces) {
          t = t.replaceAll(RegExp(r'[ \t\r\n]+'), ' ');
          // spaces between blocks mean nothing
          if (t == ' ' && (!_began || _breaks > 0)) continue;
        }
        words(t, style);
      } else if (n is dom.Element) {
        _element(n, style, depth + 1, keepSpaces);
      }
    }
  }

  /// The same, as its own piece of text (inside a quote, a cell).
  Widget _block(dom.Element e, TextStyle style, int depth) {
    final inner = _Writer(context, w)
      ..children(e.nodes, const TextStyle(), depth: depth);
    return Text.rich(
      TextSpan(children: inner.spans),
      style: TextStyle(fontSize: w.size, color: w.color).merge(style),
    );
  }

  void _element(dom.Element e, TextStyle s, int depth, bool keep) {
    void go(TextStyle style) =>
        children(e.nodes, style, depth: depth, keepSpaces: keep);
    void lines(int gap, void Function() inside) {
      down(gap);
      inside();
      down(gap);
    }

    switch (e.localName) {
      // the old-style quote of the answered message shows on its own strip
      case 'mx-reply' || 'script' || 'style' || 'head' || 'template':
        return;
      case 'br':
        if (_began) _breaks++;
      case 'p':
        lines(2, () => go(s));
      case 'div':
        lines(1, () => go(s));
      case 'b' || 'strong':
        go(s.copyWith(fontWeight: FontWeight.w700));
      case 'i' || 'em':
        go(s.copyWith(fontStyle: FontStyle.italic));
      case 'u' || 'ins':
        go(s.copyWith(decoration: TextDecoration.underline));
      case 'del' || 's' || 'strike':
        go(s.copyWith(decoration: TextDecoration.lineThrough));
      case 'sup':
        go(s.copyWith(fontFeatures: const [FontFeature.superscripts()]));
      case 'sub':
        go(s.copyWith(fontFeatures: const [FontFeature.subscripts()]));
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final level = int.parse(e.localName!.substring(1));
        lines(
          2,
          () => go(
            s.copyWith(
              fontSize: w.size * (1.5 - level * .08),
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case 'ul' || 'ol':
        // a list belongs to the words above it: no empty line between
        if (_breaks > 1) _breaks = 1;
        lines(1, () => _list(e, s, depth));
      case 'blockquote':
        lines(
          1,
          () => add(
            WidgetSpan(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.only(left: 10),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: w.color.withValues(alpha: .4),
                      width: 3,
                    ),
                  ),
                ),
                child: _block(
                  e,
                  TextStyle(color: w.color.withValues(alpha: .8)),
                  depth,
                ),
              ),
            ),
          ),
        );
      case 'pre':
        lines(1, () => add(WidgetSpan(child: _code(e.text.trimRight()))));
      case 'code':
        add(
          TextSpan(
            text: e.text,
            style: s.copyWith(
              fontFamily: 'monospace',
              fontSize: w.size * .92,
              backgroundColor: w.color.withValues(alpha: .1),
            ),
          ),
        );
      case 'a':
        _link(e, s, depth);
      case 'img':
        final src = e.attributes['src'] ?? '';
        final name = e.attributes['alt'] ?? e.attributes['title'] ?? '';
        // pictures from the web would tell their server who reads this
        if (!src.startsWith('mxc://')) return words(name, s);
        final h = (double.tryParse(e.attributes['height'] ?? '') ?? 32).clamp(
          16.0,
          128.0,
        );
        add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Tooltip(
              message: name,
              child: CoreMxcPicture(account: w.account, url: src, size: h),
            ),
          ),
        );
      case 'hr':
        lines(1, () => add(const WidgetSpan(child: Divider(height: 12))));
      case 'table':
        lines(1, () => add(WidgetSpan(child: _table(e, depth))));
      case 'details':
        lines(
          1,
          () => add(
            WidgetSpan(
              child: _Hidden(
                title: e.children
                    .where((c) => c.localName == 'summary')
                    .map((c) => c.text)
                    .firstOrNull,
                color: w.color,
                size: w.size,
                child: _block(_noTitle(e), const TextStyle(), depth),
              ),
            ),
          ),
        );
      case 'span' || 'font':
        if (e.attributes.containsKey('data-mx-spoiler')) {
          add(
            WidgetSpan(
              child: _Spoiler(color: w.color, child: _block(e, s, depth)),
            ),
          );
          return;
        }
        go(
          s.copyWith(
            color: _colour(e.attributes['data-mx-color'] ?? e.attributes['color']),
            backgroundColor: _colour(e.attributes['data-mx-bg-color']),
          ),
        );
      default:
        // anything unknown shows as its words
        go(s);
    }
  }

  static dom.Element _noTitle(dom.Element e) {
    final copy = e.clone(true);
    for (final c in copy.children.toList()) {
      if (c.localName == 'summary') c.remove();
    }
    return copy;
  }

  void _list(dom.Element e, TextStyle s, int depth) {
    var n = int.tryParse(e.attributes['start'] ?? '') ?? 1;
    for (final li in e.children.where((c) => c.localName == 'li')) {
      final mark = e.localName == 'ol' ? '${n++}.' : '•';
      down(1);
      add(
        WidgetSpan(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6, right: 8),
                child: Text(
                  mark,
                  style: TextStyle(fontSize: w.size, color: w.color),
                ),
              ),
              Flexible(child: _block(li, s, depth)),
            ],
          ),
        ),
      );
    }
  }

  void _link(dom.Element e, TextStyle s, int depth) {
    final url = e.attributes['href'] ?? '';
    if (url.isEmpty) return children(e.nodes, s, depth: depth);
    final to = coreLinkTo(url);
    final words = e.text;
    if (to != null) {
      final person = to.id.startsWith('@');
      add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _Pill(
            person: person,
            name: words.replaceFirst(RegExp(r'^(https?://\S*/)?[@#!]?'), ''),
            size: w.size,
            // on your own bubble it's in the colour of the words
            on: w.link == w.color ? w.color : null,
            onTap: () => coreOpenLink(context, w.account, url),
          ),
        ),
      );
      return;
    }
    add(
      TextSpan(
        text: words,
        style: s.merge(_linkStyle),
        // the words may claim another address: then it asks, showing the real one
        recognizer: VibeLinkTap(url)
          ..onTap = () => coreOpenLink(context, w.account, url, words),
      ),
    );
  }

  Widget _code(String text) => Container(
    margin: const EdgeInsets.symmetric(vertical: 4),
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
    decoration: BoxDecoration(
      color: w.color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(10),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: w.size * .86,
          height: 1.4,
          color: w.color,
        ),
      ),
    ),
  );

  Widget _table(dom.Element e, int depth) {
    final rows = [
      for (final r in e.getElementsByTagName('tr').take(60))
        r.children
            .where((c) => c.localName == 'td' || c.localName == 'th')
            .take(12)
            .toList(),
    ].where((r) => r.isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    // every row as long as the longest: a table needs that
    final most = rows.fold(0, (m, r) => r.length > m ? r.length : m);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: w.color.withValues(alpha: .25)),
        children: [
          for (final r in rows)
            TableRow(
              children: [
                for (var i = 0; i < most; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: i >= r.length
                        ? const SizedBox.shrink()
                        : _block(
                            r[i],
                            TextStyle(
                              fontWeight: r[i].localName == 'th'
                                  ? FontWeight.w700
                                  : null,
                            ),
                            depth,
                          ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static Color? _colour(String? hex) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex ?? '');
    return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
  }
}

/// A person or chat that's mentioned: a soft highlight.
class _Pill extends StatelessWidget {
  final bool person;
  final String name;
  final double size;
  final Color? on;
  final VoidCallback onTap;
  const _Pill({
    this.on,
    required this.person,
    required this.name,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = on ?? theme.colorScheme.primary;
    final ink = on ?? Color.lerp(
      accent,
      theme.brightness == Brightness.dark ? Colors.white : Colors.black,
      theme.brightness == Brightness.dark ? .35 : .15,
    );
    return Material(
      color: accent.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text.rich(
            TextSpan(
              children: [
                if (!person)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Icon(
                        vibeChannelIcon(name),
                        size: size * .95,
                        color: accent,
                      ),
                    ),
                  ),
                TextSpan(text: person ? '@$name' : name),
              ],
            ),
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w600,
              fontSize: size,
              height: 1.25,
            ),
          ),
        ),
      ),
    );
  }
}

/// Covered until tapped.
class _Spoiler extends StatefulWidget {
  final Color color;
  final Widget child;
  const _Spoiler({required this.color, required this.child});

  @override
  State<_Spoiler> createState() => _SpoilerState();
}

class _SpoilerState extends State<_Spoiler> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: _open ? null : 'Hidden words, tap to show',
    excludeSemantics: !_open,
    child: GestureDetector(
      onTap: () => setState(() => _open = !_open),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        foregroundDecoration: BoxDecoration(
          color: _open ? null : widget.color,
          borderRadius: BorderRadius.circular(5),
        ),
        child: widget.child,
      ),
    ),
  );
}

/// A title that opens to show more.
class _Hidden extends StatefulWidget {
  final String? title;
  final Color color;
  final double size;
  final Widget child;
  const _Hidden({
    required this.title,
    required this.color,
    required this.size,
    required this.child,
  });

  @override
  State<_Hidden> createState() => _HiddenState();
}

class _HiddenState extends State<_Hidden> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = !_open),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _open ? KeeprIcons.expand_less : KeeprIcons.expand_more,
              size: widget.size * 1.3,
              color: widget.color,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                widget.title ?? 'More',
                style: TextStyle(
                  fontSize: widget.size,
                  fontWeight: FontWeight.w600,
                  color: widget.color,
                ),
              ),
            ),
          ],
        ),
      ),
      if (_open) widget.child,
    ],
  );
}
