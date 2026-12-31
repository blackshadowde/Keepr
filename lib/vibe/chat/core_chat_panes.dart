// SPDX-License-Identifier: AGPL-3.0-or-later

// Panes of a chat on the new engine: a held message, and the threads.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/core/core_messages.dart';
import 'package:vibe/core/core_problem.dart';
import 'package:vibe/core/core_room.dart';
import 'package:vibe/core/core_words.dart';
import 'package:vibe/utils/date_time_extension.dart';
import 'package:vibe/vibe/chat/core_media.dart';
import 'package:vibe/vibe/chat/core_message_row.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_haptics.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:vibe/vibe/vibe_threads.dart';

/// The rest of what you can do with a message, and what's known about it.
Future<void> showCoreMessagePane(
  BuildContext context,
  CoreRowHost host,
  CoreMessage m, {
  required String chatId,
  List<String>? seen,
}) async {
  final media = m.media;
  final kind = m.words.kind;
  // sent, and not deleted
  final whole = m.id != null && kind != CoreKind.deleted;
  final words = m.media != null ? m.caption : m.words.text;
  final starred = whole && VibeStarred.isStarred(chatId, m.id!);
  final gallery = kind == CoreKind.photo || kind == CoreKind.video;
  final pick = await showVibeSheet<String>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: VibeSettingsStyle.page(context),
    builder: (ctx) {
      void done(String s) => Navigator.of(ctx).pop(s);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VibeCard(
                children: [
                  if (m.send == CoreSend.failed)
                    VibeSettingsRow(
                      icon: KeeprIcons.refresh,
                      title: 'Try again',
                      chevron: false,
                      onTap: () => done('again'),
                    ),
                  if (m.send != CoreSend.sent)
                    VibeSettingsRow(
                      icon: KeeprIcons.delete,
                      title: "Don't send",
                      color: const Color(0xFFDA373C),
                      chevron: false,
                      onTap: () => done('drop'),
                    ),
                  if (m.mine && m.poll != null && !m.poll!.ended && whole)
                    VibeSettingsRow(
                      icon: KeeprIcons.flag,
                      title: 'End poll',
                      chevron: false,
                      onTap: () => done('end'),
                    ),
                  if (whole && words.isNotEmpty && kind != CoreKind.locked)
                    VibeSettingsRow(
                      icon: KeeprIcons.content_copy,
                      title: 'Copy',
                      chevron: false,
                      onTap: () => done('copy'),
                    ),
                  if (whole && host.onThread != null)
                    VibeSettingsRow(
                      icon: VibeThreads.icon,
                      title: m.threadReplies > 0
                          ? 'Open thread'
                          : 'Reply in thread',
                      chevron: false,
                      onTap: () => done('thread'),
                    ),
                  if (media != null && kind != CoreKind.sticker) ...[
                    VibeSettingsRow(
                      icon: KeeprIcons.download,
                      title: gallery ? 'Save to gallery' : 'Save',
                      chevron: false,
                      onTap: () => done('save'),
                    ),
                    VibeSettingsRow(
                      icon: KeeprIcons.share,
                      title: 'Share',
                      chevron: false,
                      onTap: () => done('share'),
                    ),
                  ],
                  if (whole)
                    VibeSettingsRow(
                      icon: starred
                          ? KeeprIcons.star
                          : KeeprIcons.star_outline,
                      title: starred ? 'Unstar' : 'Star',
                      chevron: false,
                      onTap: () => done('star'),
                    ),
                  if (m.id != null)
                    VibeSettingsRow(
                      icon: KeeprIcons.visibility_off,
                      title: 'Hide on this device',
                      chevron: false,
                      onTap: () => done('hide'),
                    ),
                  if (m.sealed != null)
                    VibeSettingsRow(
                      icon: KeeprIcons.shield,
                      title: 'Quantum-safe (beta)',
                      value: m.sealed! ? 'Yes' : 'Not opened',
                      chevron: false,
                    ),
                  if (seen != null && seen.isNotEmpty)
                    VibeSettingsRow(
                      icon: KeeprIcons.visibility,
                      title: 'Seen by',
                      value: '${seen.length}',
                      onTap: () => done('seen'),
                    ),
                  VibeSettingsRow(
                    icon: KeeprIcons.schedule,
                    title: m.mine ? 'Sent' : 'From ${coreWho(m)}',
                    value: DateFormat('d MMM y, HH:mm').format(m.time),
                    chevron: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case 'copy':
      await Clipboard.setData(ClipboardData(text: words));
      VibeHaptics.light();
    case 'thread':
      host.onThread?.call(m);
    case 'save':
      await CoreMediaDo.save(context, host.account, media!, gallery: gallery);
    case 'share':
      await CoreMediaDo.share(context, host.account, media!);
    case 'seen':
      await showCorePeople(
        context,
        host.account,
        title: 'Seen by',
        people: [for (final id in seen!) host.person(id)],
      );
    case 'again':
      await coreTry(context, () async => host.messages()?.again(m));
    case 'drop':
      await coreTry(context, () async => host.messages()?.drop(m));
    case 'end':
      await coreTry(context, () async => host.messages()?.endPoll(m));
    case 'star':
      await VibeStarred.toggle(chatId, m.id!);
      VibeHaptics.light();
    case 'hide':
      await VibeHidden.hide(chatId, m.id!);
      host.onHidden();
  }
}

/// The chat's threads. Gives back the one you picked.
Future<String?> showCoreThreads(BuildContext context, CoreRoom room) =>
    showVibeSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: VibeSettingsStyle.page(context),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .75,
          ),
          child: CoreThreadList(
            room: room,
            titled: true,
            onPick: (id) => Navigator.of(ctx).pop(id),
          ),
        ),
      ),
    );

class CoreThreadList extends StatefulWidget {
  final CoreRoom room;

  /// With its name on top (a pane).
  final bool titled;
  final ValueChanged<String> onPick;
  const CoreThreadList({
    required this.room,
    required this.onPick,
    this.titled = false,
    super.key,
  });

  @override
  State<CoreThreadList> createState() => _CoreThreadListState();
}

class _CoreThreadListState extends State<CoreThreadList> {
  late final _threads = widget.room.threads();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CoreThread>>(
    future: _threads,
    builder: (ctx, s) {
      final all = s.data ?? const <CoreThread>[];
      final e = s.error;
      return ListView(
        shrinkWrap: widget.titled,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          if (widget.titled) ...[
            const Text(
              'Threads',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
          ],
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: s.connectionState != ConnectionState.done
                    ? const CircularProgressIndicator()
                    : Text(
                        e == null
                            ? 'No threads yet. Hold a message to start one.'
                            : coreSay(CoreProblem.from(e), chat: true),
                        textAlign: TextAlign.center,
                      ),
              ),
            )
          else
            VibeCard(
              children: [
                for (final t in all)
                  VibeSettingsRow(
                    icon: VibeThreads.icon,
                    title: coreShow(t.words).text.isEmpty
                        ? 'Thread'
                        : coreShow(t.words).text.replaceAll('\n', ' '),
                    subtitle:
                        '${t.replies == 1 ? '1 reply' : '${t.replies} replies'}'
                        ' · ${t.time.localizedTimeShort(ctx)}',
                    onTap: () => widget.onPick(t.id),
                  ),
              ],
            ),
        ],
      );
    },
  );
}
