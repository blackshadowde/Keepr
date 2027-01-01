// SPDX-License-Identifier: AGPL-3.0-or-later

// The text box of a chat on the new engine: words, what's attached, voice.
import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:emoji_picker_flutter/locales/default_emoji_set_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/home/core_packs_page.dart' show CoreTray;
import 'package:vibe/core/core_packs.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/core/core_chats.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/utils/markdown_context_builder.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/start_push_foreground_service.dart';
import 'package:vibe/vibe/buddy/bujji.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/chat/core_big_files.dart';
import 'package:vibe/vibe/chat/core_chat_top.dart' show CoreAnswering;
import 'package:vibe/vibe/chat/core_emoji_panel.dart';
import 'package:vibe/vibe/chat/core_files.dart';
import 'package:vibe/vibe/chat/core_pq.dart';
import 'package:vibe/vibe/chat/core_upkeep.dart';
import 'package:vibe/vibe/chat/core_write.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/screens/chat/recording_input_row.dart';
import 'package:vibe/vibe/screens/chat/recording_view_model.dart';
import 'package:vibe/vibe/screens/chat/send_location_dialog.dart';
import 'package:vibe/vibe/screens/chat/start_poll_bottom_sheet.dart';
import 'package:vibe/vibe/vibe_attach_sheet.dart';
import 'package:vibe/vibe/vibe_chunks.dart';
import 'package:vibe/vibe/vibe_contact_share.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_handle.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_live_location.dart' show VibeLive;
import 'package:vibe/vibe/vibe_mention_controller.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_pending_files.dart';
import 'package:vibe/vibe/vibe_pending_preview.dart';
import 'package:vibe/vibe/vibe_quote.dart';
import 'package:vibe/vibe/vibe_send_later.dart';
import 'package:vibe/vibe/vibe_text_sticker.dart';
import 'package:vibe/vibe/vibe_trail_cursor.dart';

/// What the next message answers or changes.
class CoreDraft extends ChangeNotifier {
  CoreMessage? answer;
  String? quote;
  CoreMessage? edit;

  /// What's in the text box.
  final words = VibeMentionController();

  /// Set by the text box: sends its words with an effect, or later.
  void Function(VibeEffect effect)? sendWith;

  /// Set by the text box: files dropped on the chat wait in it.
  void Function(List<XFile> files)? addFiles;
  VoidCallback? later;

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  void reply(CoreMessage m, [String? words]) {
    answer = m;
    quote = words;
    edit = null;
    notifyListeners();
  }

  void change(CoreMessage m) {
    edit = m;
    answer = null;
    quote = null;
    notifyListeners();
  }

  void clear() {
    if (answer == null && edit == null) return;
    answer = null;
    quote = null;
    edit = null;
    notifyListeners();
  }
}

class CoreTextBox extends StatefulWidget {
  final CoreAccount account;
  final CoreChat chat;
  final String? thread;
  final CoreDraft draft;

  /// Null until the chat has opened.
  final CoreMessages? messages;
  final CoreRoom? room;

  /// Something is on its way: the chat goes to its end.
  final VoidCallback onSent;

  /// Where the unsent words of a chat (or a thread) are kept.
  static String keyOf(String chat, String? thread) =>
      'draft_$chat${thread ?? ''}';

  /// Where its waiting files are.
  static String filesOf(String account, String chat, String? thread) =>
      '$account|$chat${thread ?? ''}|new';
  const CoreTextBox({
    required this.account,
    required this.chat,
    required this.thread,
    required this.draft,
    required this.messages,
    required this.room,
    required this.onSent,
    super.key,
  });

  @override
  State<CoreTextBox> createState() => _CoreTextBoxState();
}

/// What typing "@…" or ":…" offers.
typedef _Hint = ({CorePerson? person, Emoji? emoji, CorePackPicture? own});

class _CoreTextBoxState extends State<CoreTextBox> {
  VibeMentionController get _text => widget.draft.words;
  final _focus = FocusNode();
  final _plus = GlobalKey();

  /// Files stay in the chat's box when it's closed, until they're sent.
  late final List<XFile> _files = VibePendingFiles.waitingFor(
    CoreTextBox.filesOf(widget.account.id, widget.chat.id, widget.thread),
  );
  CoreFileChoice _how = const CoreFileChoice();

  List<CorePerson> _people = const [];
  static List<Emoji>? _emojis;

  /// Emoji from your packs and this chat's.
  List<CorePackPicture> _own = const [];
  Map<String, String> get _ownBy => {for (final e in _own) e.code: e.url};

  bool _panel = false;
  bool _empty = true;

  /// The words that were here before an edit began.
  String _before = '';
  CoreMessage? _editing;

  Timer? _keep;
  Timer? _stopped;
  DateTime? _told;

  String get _key => CoreTextBox.keyOf(widget.chat.id, widget.thread);
  CoreMessages? get _to => widget.messages;

  @override
  void initState() {
    super.initState();
    // the chat put back what was written here
    _empty = _text.text.isEmpty;
    _text.addListener(_changed);
    _focus.addListener(() {
      if (_focus.hasFocus && _panel) setState(() => _panel = false);
    });
    widget.draft
      ..addListener(_drafted)
      ..addFiles = _add
      ..sendWith = ((e) => _send(effect: e))
      ..later = () {
        final words = _text.text.trim();
        if (words.isNotEmpty) unawaited(_later(words));
      };
    if (!widget.chat.direct) unawaited(_who());
    unawaited(_packs());
  }

  Future<void> _packs() async {
    try {
      final all = await CoreTray.emoji(widget.account, widget.chat.id);
      if (mounted) setState(() => _own = all);
    } catch (_) {
      // only the usual emoji
    }
  }

  Future<void> _who() async {
    try {
      final all = await widget.account.members(widget.chat.id);
      if (mounted) {
        setState(
          () => _people = [
            for (final p in all)
              if (p.id != widget.account.id) p,
          ],
        );
      }
    } catch (_) {
      // no names to offer
    }
  }

  @override
  void dispose() {
    widget.draft
      ..removeListener(_drafted)
      ..addFiles = null
      ..sendWith = null
      ..later = null;
    _keep?.cancel();
    _stopped?.cancel();
    _quiet();
    // what's written stays for the next time, but not a half-done edit
    if (_editing == null) unawaited(_save(_text.text));
    _text.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save(String words) => words.trim().isEmpty
      ? AppSettings.store.remove(_key)
      : AppSettings.store.setString(_key, words);

  /// A reply or an edit began or ended.
  void _drafted() {
    final e = widget.draft.edit;
    if (e?.key != _editing?.key) {
      if (_editing == null) _before = _text.text;
      _editing = e;
      final words = e == null
          ? _before
          : e.media != null
          ? e.caption
          : e.words.text;
      _text.value = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );
    }
    setState(() {});
    if (widget.draft.edit != null || widget.draft.answer != null) {
      _focus.requestFocus();
    }
  }

  void _changed() {
    final empty = _text.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
    if (_editing == null) {
      _keep?.cancel();
      _keep = Timer(
        const Duration(milliseconds: 500),
        () => unawaited(_save(_text.text)),
      );
    }
  }

  /// The others see that you're writing: told at most every 20 seconds, and
  /// that you stopped after a pause.
  void _typing() {
    if (!AppSettings.sendTypingNotifications.value) return;
    _stopped?.cancel();
    _stopped = Timer(const Duration(seconds: 3), _quiet);
    final told = _told;
    if (told != null && DateTime.now().difference(told).inSeconds < 20) return;
    _told = DateTime.now();
    unawaited(widget.room?.writing(true));
  }

  void _quiet() {
    _stopped?.cancel();
    if (_told == null) return;
    _told = null;
    unawaited(widget.room?.writing(false));
  }

  // ---- sending ----

  Future<void> _send({bool once = false, VibeEffect? effect}) async {
    final to = _to;
    final words = _text.text.trim();
    final files = List.of(_files);
    if (to == null || (words.isEmpty && files.isEmpty)) return;
    // "@bujji …" is for Bujji: answered on this phone, never sent
    final ask = VibeBuddy.on ? Bujji.forBujji(words) : null;
    if (ask != null) return _bujji(ask);
    // asks first if it looks like a password or card number
    if (words.isNotEmpty && !await VibeBuddy.allowSend(context, words)) return;
    if (!mounted) return;
    final draft = widget.draft;
    final edit = draft.edit, answer = draft.answer, quote = draft.quote;
    final how = _how;
    VibeHaptics.light();
    _quiet();

    if (edit != null) {
      draft.clear();
      final before = edit.media != null ? edit.caption : edit.words.text;
      if (words.isEmpty || words == before) return;
      await coreTry(
        context,
        () => CorePq.edit(
          widget.account,
          widget.chat,
          to,
          edit,
          words,
          how: CoreWrite.read(
            words,
            _people,
            emote: edit.emote,
            emoji: _ownBy,
          ),
        ),
      );
      return;
    }

    VibeBuddy.sent.value++;
    _text.clear();
    _keep?.cancel();
    unawaited(_save(''));
    setState(() {
      _files.clear();
      _how = const CoreFileChoice();
    });
    draft.clear();
    widget.onSent();

    // one file with words: they go together
    final caption = files.length == 1 && words.isNotEmpty && quote == null;
    if (files.isNotEmpty) {
      await _sendFiles(
        files,
        how,
        caption: caption ? words : null,
        answer: caption || words.isEmpty ? answer : null,
      );
    }
    if (words.isEmpty || caption || !mounted) return;
    final me = words.startsWith('/me ');
    final said = me
        ? words.substring(4)
        : quote == null
        ? words
        : VibeQuotePicker.withQuote(quote, words);
    final ok = await coreTry(
      context,
      () => CorePq.send(
        widget.account,
        widget.chat,
        to,
        said,
        how: CoreWrite.read(
          said,
          _people,
          emote: me,
          emoji: _ownBy,
          extra: {
            if (once) CoreMessage.onceKey: true,
            if (effect != null) VibeEffects.contentKey: effect.id,
          },
        ),
        to: once ? null : answer,
      ),
    );
    // the words come back rather than being lost
    if (!ok && mounted && _text.text.isEmpty) _text.text = words;
  }

  Future<void> _sendFiles(
    List<XFile> files,
    CoreFileChoice how, {
    String? caption,
    CoreMessage? answer,
  }) async {
    final to = _to!;
    final messenger = ScaffoldMessenger.of(context);
    void say(String t) => messenger.showSnackBar(SnackBar(content: Text(t)));
    final writing = caption == null
        ? const CoreWriting()
        : CoreWrite.read(caption, _people, emoji: _ownBy);
    final service = ForegroundServices.platformSupported;
    // Keepr goes on while they're made ready, also in the background
    if (service) await ForegroundServices.startService('send_files');
    try {
      final most = await widget.account.biggest();
      for (final (i, f) in files.indexed) {
        try {
          final out = await CoreFiles.ready(f, how);
          if (most != null && out.size > most) {
            if (!mounted) {
              say('${f.name} is larger than your server takes.');
              continue;
            }
            // asks first: it goes in parts, for people with Keepr
            if (!await VibeChunks.confirmFor(
              context,
              f.name,
              out.size,
              most,
            )) {
              continue;
            }
            await CoreBigFiles.send(
              widget.account,
              widget.chat.id,
              out,
              most,
              thread: widget.thread,
            );
            continue;
          }
          await to.sendFile(
            out,
            caption: caption,
            how: writing,
            to: i == 0 ? answer : null,
          );
        } catch (e) {
          say('${f.name}: ${coreSay(e, chat: true)}');
        }
      }
    } finally {
      for (final f in files) {
        VibePendingFiles.previews.remove(f.path);
      }
      if (service) await ForegroundServices.stopService('send_files');
    }
  }

  /// The words as a sticker, in place of the words.
  Future<void> _worded(String text, VibeTextSticker style) async {
    final to = _to;
    if (to == null) return;
    // the same question as before sending words
    if (!await VibeBuddy.allowSend(context, text) || !mounted) return;
    VibeHaptics.light();
    _quiet();
    final answer = widget.draft.answer;
    widget.draft.clear();
    _text.clear();
    _keep?.cancel();
    unawaited(_save(''));
    // the keyboard can put back the word it was still composing
    Timer(const Duration(milliseconds: 300), () {
      if (mounted && _text.text.trim() == text) _text.clear();
    });
    widget.onSent();
    final ok = await coreTry(context, () async {
      final (bytes, w, h) = await VibeTextStickerBar.render(text, style);
      await to.sendFile(
        CoreOutgoing(
          name: VibeTextStickerBar.nameOf(text),
          mime: 'image/png',
          size: bytes.length,
          bytes: bytes,
          width: w,
          height: h,
          // its own small picture, so it stays see-through
          small: (bytes: bytes, width: w, height: h, mime: 'image/png'),
          sticker: true,
        ),
        how: CoreWriting(extra: {'chat.keepr.sticker_text': text}),
        to: answer,
      );
    });
    if (!ok && mounted && _text.text.isEmpty) _text.text = text;
  }

  Future<void> _voice(String path, int ms, List<int> wave, String name) async {
    final to = _to;
    if (to == null) return;
    final answer = widget.draft.answer;
    widget.draft.clear();
    widget.onSent();
    await coreTry(
      context,
      () async =>
          to.sendFile(await CoreFiles.voice(path, ms, wave, name), to: answer),
    );
  }

  /// Hold send: with an effect, later, or to open one time only.
  Future<void> _more() async {
    final words = _text.text.trim();
    if (words.isEmpty || widget.draft.edit != null) return;
    final pick = await VibeEffects.pickOption(context, words);
    if (pick == null || !mounted) return;
    if (pick is VibeEffect) return _send(effect: pick);
    if (pick == 'later') return _later(words);
    if (_files.isNotEmpty) {
      _how = CoreFileChoice(full: _how.full, once: true, hidden: _how.hidden);
    }
    await _send(once: true);
  }

  Future<void> _bujji(String ask) async {
    _text.clear();
    final reply = await Bujji.handle(
      ask,
      roomId: widget.chat.id,
      chatName: widget.chat.direct ? widget.chat.name : null,
    );
    if (!mounted) return;
    if (reply.openChat) {
      await BujjiChatPage.open(context);
    } else {
      VibeBuddy.says.value = reply.text;
    }
    reply.act?.call();
  }

  Future<void> _later(String words) async {
    final at = await VibeSendLater.pickTime(context, words);
    if (at == null || !mounted) return;
    await VibeSendLater.add(
      widget.chat.id,
      words,
      at,
      core: widget.account.id,
    );
    _text.clear();
    if (!mounted) return;
    VibeSendLater.done(
      context,
      at,
      () => showCoreScheduled(context, widget.account, widget.chat.id),
    );
  }

  // ---- attaching ----

  void _add(List<XFile> files) {
    if (!mounted || files.isEmpty) return;
    setState(() => _files.addAll(files));
    _focus.requestFocus();
  }

  void _remove(XFile f) {
    _files.remove(f);
    if (mounted) setState(() {});
  }

  void _look(XFile f, Rect? from) {
    _focus.unfocus();
    VibePendingPreview.open(
      context,
      files: _files,
      first: f,
      from: from,
      onRemove: _remove,
      onReplace: (old, edited) {
        final i = _files.indexOf(old);
        if (i < 0 || !mounted) return;
        VibePendingFiles.settled[edited] = true;
        setState(() => _files[i] = edited);
      },
      onOptions: (_) => _choose(),
    );
  }

  void _choose() {
    if (!mounted) return;
    unawaited(
      showCoreFileChoice(context, _how, (c) {
        if (mounted) setState(() => _how = c);
      }),
    );
  }

  void _attach() {
    _focus.unfocus();
    unawaited(
      VibeAttachSheet.showFor(
        context,
        VibeAttachHost(
          files: _add,
          chat: context,
          camera: () async {
            final f = await ImagePicker().pickImage(source: ImageSource.camera);
            if (f != null) _add([f]);
          },
          file: () async => _add(await selectFiles(context, allowMultiple: true)),
          poll: () => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => StartPollBottomSheet(onCreate: _poll),
            ),
          ),
          location: () => showVibeSheet<void>(
            context: context,
            isScrollControlled: true,
            useRootNavigator: true,
            backgroundColor: Colors.transparent,
            builder: (_) => SendLocationDialog(
              chat: CoreUpkeep.live(widget.account, widget.chat),
              me: CorePicture(
                account: widget.account,
                url: widget.room?.person(widget.account.id).picture,
                name: widget.room?.person(widget.account.id).name ?? 'You',
                size: 40,
                corner: 20,
              ),
              onPlace: (at, {acc, name}) async {
                await _to?.place(
                  VibeLive.geo(at.latitude, at.longitude, acc),
                  VibeLive.placeWords(at, name?.$1),
                  {
                    if (name != null)
                      VibeLive.placeKey: {
                        'name': name.$1,
                        if (name.$2.isNotEmpty) 'area': name.$2,
                      },
                  },
                );
                widget.onSent();
              },
            ),
          ),
          contacts: (_) => VibeContactShareSheet(host: _contacts()),
        ),
      ),
    );
  }

  Future<void> _poll(
    String question,
    List<String> answers, {
    required int most,
    required bool open,
  }) async {
    if (!mounted) return;
    widget.onSent();
    await coreTry(
      context,
      () async => _to?.poll(question, answers, most: most, open: open),
    );
  }

  VibeContactHost _contacts() => VibeContactHost(
    people: [
      for (final c in widget.account.chats.all)
        if (c.direct && c.person != null)
          (
            id: c.person!,
            name: c.name,
            picture: CorePicture(
              account: widget.account,
              url: c.picture,
              name: c.name,
              size: 42,
            ),
          ),
    ],
    onCard: (card, file, words) async {
      widget.onSent();
      await _to?.sendFile(
        CoreOutgoing(
          name: file,
          mime: 'text/vcard',
          size: card.length,
          bytes: card,
        ),
        caption: words,
      );
    },
    onPerson: (id) async {
      widget.onSent();
      await _to?.send('https://matrix.to/#/$id');
    },
  );

  /// Stickers and pictures from the keyboard go at once, without a frame.
  Future<void> _inserted(KeyboardInsertedContent c) async {
    final data = c.data;
    final to = _to;
    if (data == null || to == null) return;
    widget.onSent();
    await coreTry(context, () async {
      final f = await CoreFiles.ready(
        await CoreFiles.keep(data, c.mimeType),
        const CoreFileChoice(full: true),
      );
      await to.sendFile(
        CoreOutgoing(
          name: f.name,
          mime: f.mime,
          size: f.size,
          bytes: data,
          width: f.width,
          height: f.height,
          sticker: true,
        ),
      );
    });
  }

  // ---- emoji panel ----

  void _togglePanel() {
    VibeHaptics.medium();
    if (_panel) return _focus.requestFocus();
    _focus.unfocus();
    setState(() => _panel = true);
  }

  void _emoji(String e) {
    final s = _text.selection;
    final at = s.isValid ? s.start : _text.text.length;
    final end = s.isValid ? s.end : at;
    _text.value = TextEditingValue(
      text: _text.text.replaceRange(at, end, e),
      selection: TextSelection.collapsed(offset: at + e.length),
    );
  }

  void _back() {
    final s = _text.selection;
    final at = s.isValid ? s.end : _text.text.length;
    if (at == 0) return;
    // a whole emoji, however many parts it's made of
    final head = s.isValid && !s.isCollapsed
        ? _text.text.substring(0, s.start)
        : _text.text.substring(0, at).characters.skipLast(1).toString();
    _text.value = TextEditingValue(
      text: head + _text.text.substring(at),
      selection: TextSelection.collapsed(offset: head.length),
    );
  }

  // ---- what typing offers ----

  static final _at = RegExp(r'(?:^|\s)@([^\s@\[\]]*)$');
  static final _colon = RegExp(r'(?:^|\s):([\p{L}\p{N}_-]{2,})$', unicode: true);

  Iterable<_Hint> _hints(TextEditingValue v) {
    if (!v.selection.isValid || !v.selection.isCollapsed) return const [];
    final head = v.text.substring(0, v.selection.start);
    final who = _at.firstMatch(head)?[1]?.toLowerCase();
    if (who != null && !widget.chat.direct) {
      bool starts(CorePerson p) => (p.name ?? p.id).toLowerCase().startsWith(who);
      final fit = [
        for (final p in _people)
          if ((p.name ?? '').toLowerCase().contains(who) ||
              p.id.substring(1).split(':').first.toLowerCase().contains(who))
            p,
      ]..sort((a, b) {
          final r = (starts(a) ? 0 : 1) - (starts(b) ? 0 : 1);
          return r != 0
              ? r
              : (a.name ?? a.id).toLowerCase().compareTo(
                  (b.name ?? b.id).toLowerCase(),
                );
        });
      return fit.take(30).map((p) => (person: p, emoji: null, own: null));
    }
    final what = _colon.firstMatch(head)?[1]?.toLowerCase();
    if (what == null) return const [];
    final picked = AppSettings.emojiSuggestionLocale.value;
    final all = _emojis ??= [
      for (final c in getDefaultEmojiLocale(
        picked.isNotEmpty ? Locale(picked) : Localizations.localeOf(context),
      ))
        ...c.emoji,
    ];
    final fit = [
      for (final e in all)
        if (e.name.toLowerCase().contains(what)) e,
    ]..sort(
        (a, b) => a.name
            .toLowerCase()
            .indexOf(what)
            .compareTo(b.name.toLowerCase().indexOf(what)),
      );
    return [
      for (final e in _own)
        if (e.code.toLowerCase().contains(what))
          (person: null, emoji: null, own: e),
      for (final e in fit) (person: null, emoji: e, own: null),
    ].take(30);
  }

  void _take(_Hint h) {
    final v = _text.value;
    final at = v.selection.isValid ? v.selection.start : v.text.length;
    final head = v.text.substring(0, at);
    final p = h.person;
    final from = head.lastIndexOf(p != null ? '@' : ':');
    if (from < 0) return;
    final own = h.own;
    final word =
        '${p != null
            ? CoreWrite.mention(p, _people)
            : own != null
            ? ':${own.code}:'
            : h.emoji!.emoji} ';
    _text.value = TextEditingValue(
      text: head.substring(0, from) + word + v.text.substring(at),
      selection: TextSelection.collapsed(offset: from + word.length),
    );
  }

  Widget _hintList(Iterable<_Hint> hints) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: cs.surfaceContainerHigh,
          elevation: 6,
          shadowColor: Colors.black38,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 248),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: [
                for (final h in hints)
                  InkWell(
                    onTap: () => _take(h),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: _hint(cs, h),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hint(ColorScheme cs, _Hint h) {
    final p = h.person;
    if (p == null) {
      return Row(
        children: [
          SizedBox(
            width: 34,
            child: h.own != null
                ? CoreMxcPicture(
                    account: widget.account,
                    url: h.own!.url,
                    size: 26,
                  )
                : Text(h.emoji!.emoji, style: const TextStyle(fontSize: 20)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              h.own?.code ?? h.emoji!.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }
    final name = p.name ?? formatDisplayHandle(p.id);
    return Row(
      children: [
        CorePicture(
          account: widget.account,
          url: p.picture,
          name: name,
          size: 34,
          corner: 17,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                formatDisplayHandle(p.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---- the box ----

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_panel && widget.draft.edit == null,
    onPopInvokedWithResult: (did, _) {
      if (did) return;
      if (_panel) return setState(() => _panel = false);
      widget.draft.clear();
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SafeArea(
          top: false,
          bottom: !_panel,
          child: RecordingViewModel(
            builder: (context, r) => r.isRecording
                ? RecordingInputRow(
                    state: r,
                    onSend: _voice,
                    onAgain: () => r.recordAgain(),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VibeTextStickerRow(
                        words: _text,
                        on: () =>
                            _to != null &&
                            _files.isEmpty &&
                            widget.draft.edit == null,
                        onPick: _worded,
                      ),
                      _row(r),
                    ],
                  ),
          ),
        ),
        if (_panel && widget.room != null)
          CoreEmojiPanel(
            account: widget.account,
            room: widget.room!,
            onEmoji: _emoji,
            onBackspace: _back,
            onSticker: (s) {
              setState(() => _panel = false);
              widget.onSent();
              coreTry(context, () async => _to?.sticker(s));
            },
          ),
      ],
    ),
  );

  Widget _row(RecordingViewModelState r) {
    final cs = Theme.of(context).colorScheme;
    final draft = widget.draft;
    final edit = draft.edit;
    final answer = draft.answer;
    final speak =
        PlatformInfos.platformCanRecord &&
        _empty &&
        _files.isEmpty &&
        edit == null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(8, 6, 0, 6),
            padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
            decoration: BoxDecoration(
              color: VibeLight.card(context, cs.surfaceContainerHigh),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  // opens smoothly, closes at once: the sent message lands then
                  duration: Duration(
                    milliseconds: answer == null && edit == null ? 1 : 250,
                  ),
                  curve: Curves.easeOutCubic,
                  child: answer != null || edit != null
                      ? CoreAnswering(
                          to: (answer ?? edit)!,
                          quote: draft.quote,
                          editing: edit != null,
                          onClose: draft.clear,
                        )
                      : const SizedBox(width: double.infinity),
                ),
                VibePendingFilesStrip(
                  files: _files,
                  onRemove: _remove,
                  onOpen: _look,
                  from: _plus,
                ),
                if (_files.isNotEmpty && !_how.none)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _choose,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                      child: Row(
                        children: [
                          Icon(KeeprIcons.tune, size: 16, color: cs.primary),
                          const SizedBox(width: 6),
                          Text(
                            _how.words,
                            style: TextStyle(fontSize: 13, color: cs.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, right: 4),
                        child: _field(cs),
                      ),
                    ),
                    if (edit == null)
                      // +: tap to attach, hold for emoji
                      Tooltip(
                        key: _plus,
                        message: _panel ? 'Keyboard' : 'Attach · hold for emoji',
                        child: InkResponse(
                          radius: 22,
                          onTap: _panel ? _togglePanel : _attach,
                          onLongPress: _panel ? null : _togglePanel,
                          child: SizedBox.square(
                            dimension: 40,
                            child: Icon(
                              _panel ? KeeprIcons.keyboard : KeeprIcons.add,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: IconButton(
            // no tooltip on send: it would take the hold for itself
            tooltip: speak ? L10n.of(context).voiceMessage : null,
            style: IconButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              fixedSize: const Size(48, 48),
            ),
            onPressed: _to == null
                ? null
                : speak
                ? () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        L10n.of(context).longPressToRecordVoiceMessage,
                      ),
                    ),
                  )
                : _send,
            onLongPress: speak ? r.startRecording : _more,
            icon: Icon(
              speak
                  ? KeeprIcons.mic_none
                  : edit != null
                  ? KeeprIcons.check
                  : KeeprIcons.send,
              size: 23,
              semanticLabel: speak
                  ? null
                  : edit != null
                  ? 'Save'
                  : 'Send',
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(ColorScheme cs) {
    final enter = AppSettings.sendOnEnter.value == true;
    return RawAutocomplete<_Hint>(
      textEditingController: _text,
      focusNode: _focus,
      optionsBuilder: _hints,
      optionsViewOpenDirection: OptionsViewOpenDirection.up,
      optionsViewBuilder: (_, _, hints) => _hintList(hints),
      fieldViewBuilder: (context, _, _, _) => VibeTrailCursor(
        controller: _text,
        focusNode: _focus,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: TextField(
          controller: _text,
          focusNode: _focus,
          cursorColor: Colors.transparent,
          minLines: 1,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          textInputAction: enter && PlatformInfos.isMobile
              ? TextInputAction.send
              : null,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => _typing(),
          onSubmitted: (_) => _send(),
          // the keyboard stays open after sending with it
          onEditingComplete: () {},
          contextMenuBuilder: (_, e) =>
              MarkdownContextBuilder(editableTextState: e, controller: _text),
          contentInsertionConfiguration: ContentInsertionConfiguration(
            onContentInserted: _inserted,
          ),
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: widget.thread != null
                ? 'Reply in thread'
                : 'Message ${widget.chat.name}',
            hintMaxLines: 1,
            hintStyle: TextStyle(
              fontSize: 16,
              overflow: TextOverflow.ellipsis,
              color: cs.onSurfaceVariant,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 9),
          ),
        ),
        ),
      ),
    );
  }

  /// Enter on a real keyboard sends; with Shift it starts a new line. The
  /// one on the screen has no key of its own, so it isn't meant here.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final key = e.physicalKey;
    if (e is KeyUpEvent ||
        HardwareKeyboard.instance.isShiftPressed ||
        (key != PhysicalKeyboardKey.enter &&
            key != PhysicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) unawaited(_send());
    return KeyEventResult.handled;
  }
}
