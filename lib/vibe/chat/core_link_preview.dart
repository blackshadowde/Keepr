// SPDX-License-Identifier: AGPL-3.0-or-later

// The card of a link in a message, on the new engine.
import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/chat/core_rich_text.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_links.dart';
import 'package:vibe/vibe/vibe_low_data.dart';

/// What a page says about itself.
class CorePage {
  final String? title;
  final String? words;
  final String? picture;
  const CorePage(this.title, this.words, this.picture);

  bool get empty => title == null && words == null && picture == null;
}

abstract class CoreLinks {
  static final _url = RegExp(
    r'https?://[^\s<>"]+[^\s<>".,;:!?)\]}'
    "'"
    r']',
    caseSensitive: false,
  );

  /// Every web address in some words. People and chats aren't pages.
  static List<String> allIn(String words) => [
    for (final m in _url.allMatches(words))
      if (coreLinkTo(m.group(0)!) == null) m.group(0)!,
  ];

  // one request per link per app run
  static final _asked = <String, Future<CorePage?>>{};
  static final _got = <String, CorePage?>{};

  /// The link that gets a card. Your server fetches the page, so in an
  /// encrypted chat only if you allowed that.
  static String? of(CoreMessage m, {required bool encrypted}) {
    if (m.words.kind != CoreKind.text ||
        !AppSettings.vibeLinkPreviews.value ||
        (encrypted && !AppSettings.vibeLinkPreviewsEncrypted.value)) {
      return null;
    }
    final url = _url.firstMatch(m.words.text)?.group(0);
    // people and chats have their own look in the text
    return url == null || coreLinkTo(url) != null ? null : url;
  }

  static CorePage? now(String url) => _got[url];

  static Future<CorePage?> page(CoreAccount account, String url, DateTime at) =>
      _asked[url] ??= () async {
        try {
          final j = await account.linkPreview(url, at);
          String? word(String k) {
            final v = j[k];
            final t = v is String ? v.trim() : '';
            return t.isEmpty ? null : t;
          }

          final p = CorePage(
            word('og:title'),
            word('og:description'),
            VibeLowData.on ? null : word('og:image'),
          );
          return _got[url] = p.empty ? null : p;
        } catch (_) {
          return _got[url] = null;
        }
      }();
}

/// The words, and under them the link's card once it's here. The link itself
/// then leaves the start or end of the words: the card opens it.
class CoreWithPreview extends StatefulWidget {
  final CoreAccount account;
  final String url;
  final DateTime at;
  final String text;

  /// The words without (or with) the link; null when nothing is left.
  final Widget? Function(String text) words;
  const CoreWithPreview({
    required this.account,
    required this.url,
    required this.at,
    required this.text,
    required this.words,
    super.key,
  });

  @override
  State<CoreWithPreview> createState() => _CoreWithPreviewState();
}

class _CoreWithPreviewState extends State<CoreWithPreview> {
  late CorePage? _page = CoreLinks.now(widget.url);

  @override
  void initState() {
    super.initState();
    if (_page == null) _ask();
  }

  @override
  void didUpdateWidget(CoreWithPreview old) {
    super.didUpdateWidget(old);
    if (old.url == widget.url) return;
    _page = CoreLinks.now(widget.url);
    if (_page == null) _ask();
  }

  void _ask() {
    final url = widget.url;
    CoreLinks.page(widget.account, url, widget.at).then((p) {
      if (mounted && p != null && url == widget.url) setState(() => _page = p);
    });
  }

  String get _rest {
    final t = widget.text.trim(), u = widget.url;
    if (t.startsWith(u)) return t.substring(u.length).trim();
    if (t.endsWith(u)) return t.substring(0, t.length - u.length).trim();
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page == null) return widget.words(widget.text) ?? const SizedBox();
    final rest = _rest;
    final words = rest.isEmpty ? null : widget.words(rest);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [?words, _card(context, page)],
    );
  }

  Widget _card(BuildContext context, CorePage page) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = widget.url;
    // the real address, not the name a page gives itself
    final site = Uri.tryParse(url)?.host.replaceFirst(RegExp(r'^www\.'), '');
    final picture = page.picture;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      // the message's hold finds it too
      child: MetaData(
        metaData: VibeLinkHit(url),
        behavior: HitTestBehavior.translucent,
        child: Material(
          color: dark
              ? Colors.black.withValues(alpha: .22)
              : Colors.white.withValues(alpha: .7),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => coreOpenLink(context, widget.account, url),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (picture != null && picture.startsWith('mxc://'))
                  AspectRatio(
                    aspectRatio: 1.92,
                    child: CoreMxcPicture(
                      account: widget.account,
                      url: picture,
                      size: double.infinity,
                      px: 640,
                      fit: BoxFit.cover,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      if (site != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Icon(
                              KeeprIcons.link,
                              size: 14,
                              color: cs.onSurfaceVariant,
                            ),
                            Flexible(
                              child: Text(
                                site,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (page.title != null)
                        Text(
                          page.title!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      if (page.words != null)
                        Text(
                          page.words!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
