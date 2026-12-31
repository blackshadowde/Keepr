// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:vibe/vibe/vibe_emoji_files.dart';
import 'package:vibe/vibe/vibe_low_data.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:flutter/material.dart';

/// Google's Noto Animated Emoji (CC BY 4.0): every emoji has its own
/// animation (a laughing face rocks, fire flickers, a heart beats…).
/// The common ones come with Keepr. The others are fetched from Google Fonts
/// once and kept ([VibeEmojiFiles]); until then, without an animation and in
/// Low data mode it's the normal emoji.
class VibeAnimatedEmoji extends StatefulWidget {
  final String emoji;
  final double size;
  const VibeAnimatedEmoji(this.emoji, {this.size = 32, super.key});

  /// Noto's file name: code points in lowercase hex joined by "_".
  static String code(String emoji) =>
      emoji.runes.map((r) => r.toRadixString(16)).join('_');

  static String url(String code) =>
      'https://fonts.gstatic.com/s/e/notoemoji/latest/$code/512.webp';

  @override
  State<VibeAnimatedEmoji> createState() => _VibeAnimatedEmojiState();
}

class _VibeAnimatedEmojiState extends State<VibeAnimatedEmoji> {
  late List<String> _codes = _candidates();
  File? _file;
  bool _none = false;
  Timer? _again;

  /// The one that comes with Keepr: fine for a small emoji, and the start of
  /// a big one until the sharp one is here.
  late String? _own = VibeEmojiFiles.own(widget.emoji);

  List<String> _candidates() {
    final full = VibeAnimatedEmoji.code(widget.emoji);
    final bare = full.replaceAll('_fe0f', '');
    return {full, bare}.toList();
  }

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void didUpdateWidget(VibeAnimatedEmoji old) {
    super.didUpdateWidget(old);
    if (old.emoji != widget.emoji) {
      _codes = _candidates();
      _own = VibeEmojiFiles.own(widget.emoji);
      _again?.cancel();
      _file = null;
      _none = false;
      _find();
    }
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  void _find() {
    if (kIsWeb || VibeLowData.on) return;
    // here already: it moves from the first frame
    for (final c in _codes) {
      _file ??= VibeEmojiFiles.known(c);
    }
    if (_file == null && (_own == null || widget.size > 48)) {
      unawaited(_fetch());
    }
  }

  Future<void> _fetch() async {
    final codes = _codes;
    final f = await VibeEmojiFiles.get(codes);
    if (!mounted || !identical(codes, _codes)) return;
    if (f != null) {
      setState(() => _file = f);
    } else if (!codes.every(VibeEmojiFiles.knows)) {
      // no connection just now
      _again = Timer(const Duration(seconds: 20), _fetch);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plain = SizedBox(
      width: widget.size,
      height: widget.size,
      child: Center(
        child: Text(
          widget.emoji,
          style: TextStyle(fontSize: widget.size * 0.78, height: 1),
        ),
      ),
    );
    if (_none || (_own == null && (VibeLowData.on || (!kIsWeb && _file == null)))) {
      return plain;
    }
    // Start decoding the animation only after the pane has slid in, so the
    // slide stays smooth (the plain emoji looks the same meanwhile).
    return VibeSettled(placeholder: plain, child: _network(plain));
  }

  Widget _network(Widget plain) {
    final file = _file;
    // no bigger than it shows: many small ones stay light
    final px = (widget.size * MediaQuery.devicePixelRatioOf(context)).round();
    Widget frames(BuildContext _, Widget child, int? frame, bool sync) =>
        frame == null && !sync ? plain : child;
    Widget error(BuildContext _, Object _, StackTrace? _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_none) setState(() => _none = true);
      });
      return plain;
    }

    final own = _own;
    if (file == null && own != null) {
      return Image.asset(
        own,
        width: widget.size,
        height: widget.size,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        frameBuilder: frames,
        errorBuilder: error,
      );
    }
    return file == null
        ? Image.network(
            VibeAnimatedEmoji.url(_codes.last),
            width: widget.size,
            height: widget.size,
            gaplessPlayback: true,
            frameBuilder: frames,
            errorBuilder: error,
          )
        : Image.file(
            file,
            width: widget.size,
            height: widget.size,
            cacheWidth: px < 512 ? px : null,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            frameBuilder: frames,
            errorBuilder: error,
          );
  }
}

/// A message of only emojis: no bubble, and the fewer the bigger. One alone
/// bursts when tapped.
class VibeBigEmoji extends StatelessWidget {
  final List<String> emojis;
  final void Function(BuildContext context, String emoji)? onTap;
  const VibeBigEmoji(this.emojis, {this.onTap, super.key});

  static final _one = RegExp(
    r'^(\p{Extended_Pictographic}|\p{Regional_Indicator}{2}|[0-9#*]\uFE0F?\u20E3)',
    unicode: true,
  );

  /// The emojis of [text] when it's nothing else (and not a whole page).
  static List<String>? read(String text) {
    final all = [
      for (final c in text.characters)
        if (c.trim().isNotEmpty) c,
    ];
    return all.isEmpty || all.length > 24 || !all.every(_one.hasMatch)
        ? null
        : all;
  }

  static double sizeOf(int count) => switch (count) {
    1 => 110,
    2 => 84,
    3 => 68,
    < 7 => 52,
    _ => 40,
  };

  @override
  Widget build(BuildContext context) {
    final size = sizeOf(emojis.length);
    final tap = onTap;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final e in emojis)
            emojis.length > 1 || tap == null
                ? VibeAnimatedEmoji(e, size: size)
                : Builder(
                    builder: (context) => GestureDetector(
                      onTap: () => tap(context, e),
                      child: VibeAnimatedEmoji(e, size: size),
                    ),
                  ),
        ],
      ),
    );
  }
}
