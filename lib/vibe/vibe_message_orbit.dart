// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:vibe/vibe/vibe_glyphs.dart';
import 'package:matrix/matrix.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:vibe/vibe/screens/chat/chat.dart';
import 'package:vibe/vibe/vibe_drop_menu.dart';
import 'package:vibe/vibe/vibe_emoji_sheet.dart';
import 'package:vibe/vibe/vibe_event_body.dart';
import 'package:vibe/vibe/vibe_message_menu.dart';
import 'package:vibe/vibe/vibe_starred.dart';
import 'package:vibe/vibe/vibe_threads.dart';
import 'package:vibe/vibe/buddy/bujji_life.dart';

/// Long-press menu: a drop leaves the held message and opens into its
/// actions, a second one into the quick reactions (VibeDropMenu). Slide onto
/// an action without lifting and let go, or lift and tap.
abstract class VibeMessageOrbit {
  /// The held message (set by the message as it's held).
  static void hold(RenderBox box) => VibeDropMenu.hold(box);

  /// The finger that opened the menu, still down. The held message's own
  /// gesture reports it, so the menu follows it even though it opened on top.
  static void move(Offset global) => VibeDropMenu.move(global);
  static void release(Offset global) => VibeDropMenu.release(global);

  /// The menu for [event], or the plain sheet when the message's place isn't
  /// known.
  static Future<void> show(
    BuildContext context,
    ChatController controller,
    Event event,
  ) {
    final held = VibeDropMenu.take();
    if (held == null || controller.timeline == null) {
      held?.picture?.dispose();
      return VibeMessageMenu.sheet(context, controller, event);
    }
    final room = event.room;
    return VibeDropMenu.show(
      context,
      held: held,
      own: event.senderId == room.client.userID,
      actions: _Actions(controller, event).build(),
      onReact: (emoji) => room.sendReaction(event.eventId, emoji),
      onAllEmoji: () async {
        final parent = controller.context;
        if (!parent.mounted) return;
        final emoji = await VibeEmojiSheet.pick(parent, room: room);
        if (emoji != null) await room.sendReaction(event.eventId, emoji);
      },
    );
  }
}

/// What can be done with one message.
class _Actions {
  final ChatController c;
  final Event e;
  const _Actions(this.c, this.e);

  Future<void> _withSelection(FutureOr<void> Function() action) =>
      c.withOne(e, action);

  void _edit() {
    final timeline = c.timeline;
    if (timeline == null) return;
    BujjiLife.use('edit', e.eventId);
    final text = e
        .getDisplayEvent(timeline)
        .vibeBodyFallback(
          MatrixLocals(L10n.of(c.context)),
          withSenderNamePrefix: false,
          hideReply: true,
        );
    // ignore: invalid_use_of_protected_member
    c.setState(() {
      if (c.editEvent == null) c.pendingText = c.sendController.text;
      c.replyEvent = null;
      c.replyQuote = null;
      c.editEvent = e;
      c.sendController.text = text;
      c.sendController.selection = TextSelection.collapsed(
        offset: text.length,
      );
    });
    c.inputFocus.requestFocus();
  }

  List<VibeDropAction> build() {
    final own = e.senderId == e.room.client.userID;
    final canSend = e.room.canSendDefaultMessages;
    final text = {
      MessageTypes.Text,
      MessageTypes.Notice,
      MessageTypes.Emote,
    }.contains(e.messageType);
    c.selectedEvents
      ..clear()
      ..add(e);
    final canRedact = c.canRedactSelectedEvents;
    final canPin = c.canPinSelectedEvents;
    c.selectedEvents.clear();
    final canEdit =
        own &&
        !c.isArchived &&
        e.type == EventTypes.Message &&
        !e.redacted &&
        text &&
        e.status != EventStatus.error &&
        e.status != EventStatus.sending;
    final pinned = e.room.pinnedEventIds.contains(e.eventId);
    final starred = VibeStarred.isStarred(e.room.id, e.eventId);
    final parent = c.context;
    return [
      if (canSend)
        VibeDropAction(
          VibeGlyph.reply,
          'Reply',
          () => c.replyAction(replyTo: e),
        ),
      if (canEdit) VibeDropAction(VibeGlyph.edit, 'Edit', _edit),
      // pick some words to copy or quote; its numbers to copy
      if (text && !e.redacted)
        VibeDropAction(
          VibeGlyph.select,
          'Select',
          () => c.quotePartAction(e),
        ),
      VibeDropAction(
        VibeGlyph.copy,
        'Copy',
        () => _withSelection(c.copyEventsAction),
      ),
      VibeDropAction(
        VibeGlyph.forward,
        'Forward',
        () => _withSelection(c.forwardEventsAction),
      ),
      if (!own && canSend && c.activeThreadId == null)
        VibeDropAction(
          VibeGlyph.thread,
          VibeThreads.isPinned(e.room.id, e.eventId) ? 'Open thread' : 'Thread',
          () => c.createThread(e),
        ),
      if (canPin)
        VibeDropAction(
          VibeGlyph.pin,
          pinned ? 'Unpin' : 'Pin',
          () => _withSelection(c.pinEvent),
          off: pinned,
        ),
      if (!own)
        VibeDropAction(
          starred ? VibeGlyph.starred : VibeGlyph.star,
          starred ? 'Unstar' : 'Star',
          () => VibeStarred.toggle(e.room.id, e.eventId),
        ),
      if (own && canRedact)
        VibeDropAction(
          VibeGlyph.delete,
          'Delete',
          () => c.redactEventsAction(only: e),
          danger: true,
        ),
      // everything else (info, report, hide, star on yours) in the sheet
      VibeDropAction(
        VibeGlyph.more,
        'More',
        () {
          if (parent.mounted) VibeMessageMenu.sheet(parent, c, e);
        },
      ),
    ];
  }
}
