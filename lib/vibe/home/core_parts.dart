// SPDX-License-Identifier: AGPL-3.0-or-later

// Small pieces the screens on the new engine share.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/vibe/home/core_person.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';

/// A problem in plain words. [chat] is about a chat, not about signing in.
String coreSay(Object e, {bool chat = false}) {
  final p = CoreProblem.from(e);
  return switch (p.kind) {
    CoreTrouble.noServer =>
      "Can't find that server. Check its address and your connection.",
    CoreTrouble.oldServer =>
      "This server doesn't have the newer sync that the new engine needs.",
    CoreTrouble.wrongPassword =>
      chat ? "You're not allowed to do that." : 'Wrong name or password.',
    CoreTrouble.wrongKey => "That isn't this account's recovery key.",
    CoreTrouble.needsPassword => 'Your password is needed for this.',
    CoreTrouble.weakPassword =>
      'The server wants a stronger password: longer, with numbers and signs.',
    CoreTrouble.nameTaken => 'That username is taken.',
    CoreTrouble.badName => "The server doesn't allow that username.",
    CoreTrouble.emailTaken => 'There is an account with that email already.',
    CoreTrouble.emailWaits => 'Open the link in the email first.',
    CoreTrouble.closed =>
      "This server doesn't make accounts from apps. Use its website, then "
          'sign in here.',
    CoreTrouble.badFile => "That isn't a key file, or not its password.",
    CoreTrouble.cancelled => 'Stopped.',
    CoreTrouble.elsewhere =>
      "Your server does this on its own page, not in Keepr.",
    CoreTrouble.tooMany => 'Too many tries. Wait a little.',
    CoreTrouble.signedOut => 'This sign-in ended. Sign out and in again.',
    CoreTrouble.offline => 'No connection.',
    CoreTrouble.other => "That didn't work.",
  };
}

/// Does something with a chat; a problem shows at the bottom of the screen.
/// True when it worked.
Future<bool> coreTry(BuildContext context, Future<void> Function() work) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await work();
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(coreSay(e, chat: true))));
    return false;
  }
}

/// A call's message without its link; null for any other words.
({IconData? icon, String text})? _call(String words) {
  final m = _callWords.firstMatch(words);
  if (m == null) return null;
  final video = m[1] == 'Video';
  return (
    icon: video ? KeeprIcons.videocam : KeeprIcons.call,
    text: '${m[1]} call${m[2] ?? ''}',
  );
}

final _callWords = RegExp(
  r'^(Video|Voice) call(?: · join: https://\S+|( ended))$',
);

/// What a message shows as: an icon for the kind, and its words.
({IconData? icon, String text}) coreShow(CoreWords? w) => switch (w?.kind) {
  null || CoreKind.notice || CoreKind.other => (icon: null, text: ''),
  CoreKind.text => _call(w!.text) ?? (icon: null, text: w.text),
  CoreKind.photo => (icon: KeeprIcons.photo, text: 'Photo'),
  CoreKind.video => (icon: KeeprIcons.videocam, text: 'Video'),
  CoreKind.voice => (icon: KeeprIcons.mic, text: 'Voice message'),
  CoreKind.audio => (icon: KeeprIcons.music_note, text: w!.text),
  CoreKind.file => (icon: KeeprIcons.description, text: w!.text),
  CoreKind.location => (icon: KeeprIcons.place, text: 'Location'),
  CoreKind.sticker => (icon: KeeprIcons.emoji_emotions, text: 'Sticker'),
  CoreKind.poll => (icon: KeeprIcons.poll, text: w!.text),
  CoreKind.deleted => (icon: KeeprIcons.delete, text: 'Deleted message'),
  CoreKind.once => (icon: KeeprIcons.looks_one, text: 'View once'),
  CoreKind.sealed => (
    icon: KeeprIcons.shield,
    text: 'Quantum-safe message',
  ),
  CoreKind.locked => (
    icon: KeeprIcons.lock,
    text: "Can't be read on this device yet",
  ),
};

/// What a picture is, from its first bytes.
String corePictureKind(Uint8List b) => switch (b) {
  [0x89, 0x50, 0x4E, 0x47, ...] => 'image/png',
  [0x47, 0x49, 0x46, ...] => 'image/gif',
  [0x52, 0x49, 0x46, 0x46, ...] => 'image/webp',
  _ => 'image/jpeg',
};

String coreMembers(int n) => n == 1 ? '1 member' : '$n members';

/// A chat's newest message in one line, or what kind of chat it is.
class CorePreview extends StatelessWidget {
  final CoreChat chat;
  final int maxLines;
  final TextStyle style;
  const CorePreview(
    this.chat, {
    required this.style,
    this.maxLines = 1,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final last = coreShow(chat.last);
    final some = last.text.isNotEmpty;
    final text = some
        ? '${chat.lastIsMine ? 'You: ' : ''}${last.text}'
        : chat.direct
        ? 'Encrypted chat'
        : coreMembers(chat.members);
    return Text.rich(
      TextSpan(
        children: [
          if (some && last.icon != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  last.icon,
                  size: (style.fontSize ?? 14) * 1.1,
                  color: style.color,
                ),
              ),
            ),
          TextSpan(text: text),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// Your own picture.
class CoreMyPicture extends StatefulWidget {
  final CoreAccount account;
  final double size;
  const CoreMyPicture({required this.account, required this.size, super.key});

  @override
  State<CoreMyPicture> createState() => _CoreMyPictureState();
}

class _CoreMyPictureState extends State<CoreMyPicture> {
  late final _me = widget.account.person(widget.account.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<CorePerson>(
    future: _me,
    builder: (_, s) => CorePicture(
      account: widget.account,
      url: s.data?.picture,
      name: s.data?.name ?? widget.account.id,
      size: widget.size,
      corner: widget.size / 2,
    ),
  );
}

/// A picture with smooth corners; the first letter until it's there.
class CorePicture extends StatefulWidget {
  final CoreAccount account;
  final String? url;
  final String name;
  final double size;
  final double? corner;
  const CorePicture({
    required this.account,
    required this.url,
    required this.name,
    this.size = 52,
    this.corner,
    super.key,
  });

  /// The pictures kept for scrolling go; they load again when shown.
  static void forget() => _CorePictureState._kept.clear();

  @override
  State<CorePicture> createState() => _CorePictureState();
}

class _CorePictureState extends State<CorePicture> {
  // the last few hundred, so scrolling back shows them at once
  static final _kept = <String, Uint8List>{};
  Uint8List? _bytes;

  // two sizes are enough: rows, and big ones
  int get _px => widget.size > 56 ? 320 : 160;
  String get _key => '${widget.url}|$_px';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(CorePicture old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) unawaited(_load());
  }

  Future<void> _load() async {
    final url = widget.url;
    final key = _key;
    _bytes = url == null ? null : _kept[key];
    if (url == null || _bytes != null) return;
    try {
      final b = await widget.account.picture(url, _px);
      if (_kept.length > 300) _kept.remove(_kept.keys.first);
      _kept[key] = b;
      if (mounted && _key == key) setState(() => _bytes = b);
    } catch (_) {
      // the letter stays
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bytes = _bytes;
    final size = widget.size;
    final name = widget.name.replaceFirst(RegExp('^[@#!]'), '');
    final corner = BorderRadius.circular(widget.corner ?? size * .23);
    final plain = VibeClassic.on
        ? VibeClassic.letter(name, cs.brightness == Brightness.dark)
        : null;
    final letter = Text(
      name.characters.isEmpty ? '' : name.characters.first.toUpperCase(),
      style: TextStyle(
        fontSize: size * .4,
        fontWeight: plain == null ? null : FontWeight.w600,
        color: plain?.ink ?? cs.onPrimaryContainer,
      ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: plain?.fill ?? cs.primaryContainer,
        shape: RoundedSuperellipseBorder(borderRadius: corner),
      ),
      // a hairline keeps the shape on white-sided pictures
      foregroundDecoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: corner,
          side: BorderSide(
            color: cs.outlineVariant.withValues(alpha: .35),
            width: .6,
          ),
        ),
      ),
      alignment: Alignment.center,
      child: bytes == null
          ? letter
          : Image.memory(
              bytes,
              width: size,
              height: size,
              cacheWidth: _px,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => letter,
            ),
    );
  }
}

/// How many new messages; a dot when it was marked unread by hand.
class CoreCount extends StatelessWidget {
  final int count;
  final bool dot;
  final Color? color;
  final Color? ink;
  const CoreCount(this.count, {this.dot = false, this.color, this.ink, super.key});

  @override
  Widget build(BuildContext context) {
    if (count == 0 && !dot) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final size = count > 0 ? 20.0 : 10.0;
    return Container(
      constraints: BoxConstraints(minWidth: size),
      height: size,
      padding: EdgeInsets.symmetric(horizontal: count > 0 ? 6 : 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? cs.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: count == 0
          ? null
          : Text(
              count > 99 ? '99+' : '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ink ?? cs.onPrimary,
              ),
            ),
    );
  }
}

/// A small picture by its address (an emoji of a group in the text).
class CoreMxcPicture extends StatefulWidget {
  final CoreAccount account;
  final String url;
  final double size;
  final int px;
  final BoxFit fit;
  const CoreMxcPicture({
    required this.account,
    required this.url,
    required this.size,
    this.px = 160,
    this.fit = BoxFit.contain,
    super.key,
  });

  @override
  State<CoreMxcPicture> createState() => _CoreMxcPictureState();
}

class _CoreMxcPictureState extends State<CoreMxcPicture> {
  late final _bytes = widget.account.picture(widget.url, widget.px);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (_, s) => s.data == null
          ? const SizedBox.shrink()
          : Image.memory(
              s.data!,
              fit: widget.fit,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
    ),
  );
}

/// A list of people in a pane (who reacted, who has seen it).
Future<void> showCorePeople(
  BuildContext context,
  CoreAccount account, {
  required String title,
  required List<CorePerson> people,
}) => showVibeSheet<void>(
  context: context,
  useRootNavigator: true,
  showDragHandle: true,
  isScrollControlled: true,
  backgroundColor: VibeSettingsStyle.page(context),
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .6),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final p in people)
            VibeSettingsRow(
              leading: CorePicture(
                account: account,
                url: p.picture,
                name: p.name ?? p.id,
                size: 40,
              ),
              title: p.name ?? formatDisplayHandle(p.id),
              chevron: false,
              onTap: () {
                Navigator.pop(ctx);
                if (context.mounted) {
                  unawaited(CorePersonPane.show(context, account, p));
                }
              },
            ),
        ],
      ),
    ),
  ),
);
