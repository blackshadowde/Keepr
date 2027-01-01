// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_call.dart';
import 'package:vibe/vibe/vibe_sticker.dart';
import 'dart:math';

import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/vibe/screens/chat/events/poll.dart';
import 'package:vibe/vibe/screens/chat/events/video_player.dart';
import 'package:vibe/vibe/vibe_animated_emoji.dart';
import 'package:vibe/vibe/vibe_effects.dart';
import 'package:vibe/vibe/vibe_media_viewer.dart';
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:vibe/vibe/vibe_slash.dart';
import 'package:vibe/vibe/vibe_link_preview.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/utils/event_checkbox_extension.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/url_launcher.dart';
import 'audio_player.dart';
import 'cute_events.dart';
import 'html_message.dart';
import 'image_bubble.dart';
import 'package:vibe/vibe/vibe_live_location.dart';
import 'message_download_content.dart';

class MessageContent extends StatelessWidget {
  final Event event;
  final Color textColor;
  final Color linkColor;
  final void Function(Event)? onInfoTab;
  final BorderRadius borderRadius;
  final Timeline timeline;
  final bool selected;
  final Set<String> bigEmojis;

  /// Leave out a quote at the start (it shows on the reply line instead).
  final bool hideQuote;

  /// A link at the start or end of the text whose preview card shows: the
  /// card opens it, so it's left out of the text.
  final String? hideUrl;

  /// A photo or video in its message's card is this big.
  final Size? mediaSize;

  const MessageContent(
    this.event, {
    this.onInfoTab,
    super.key,
    required this.timeline,
    required this.textColor,
    required this.linkColor,
    required this.borderRadius,
    required this.selected,
    required this.bigEmojis,
    this.hideQuote = false,
    this.hideUrl,
    this.mediaSize,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = VibeTextSize.message;
    final buttonTextColor = textColor;
    switch (event.type) {
      case EventTypes.Message:
      case EventTypes.Encrypted:
      case EventTypes.Sticker:
        switch (event.messageType) {
          case MessageTypes.Image:
          case MessageTypes.Sticker:
            if (event.redacted) continue textmessage;
            // Vibe text stickers: shown like stickers, no frame
            final vibeSticker = event.isVibeSticker &&
                event.messageType != MessageTypes.Sticker;
            final maxSize =
                event.messageType == MessageTypes.Sticker || vibeSticker
                ? (vibeSticker ? 150.0 : 128.0)
                : 256.0;
            final w = event.content
                .tryGetMap<String, Object?>('info')
                ?.tryGet<int>('w');
            final h = event.content
                .tryGetMap<String, Object?>('info')
                ?.tryGet<int>('h');
            var width = maxSize;
            var height = maxSize;
            var fit = event.messageType == MessageTypes.Sticker || vibeSticker
                ? BoxFit.contain
                : BoxFit.cover;
            if (w != null && h != null) {
              fit = BoxFit.contain;
              if (w > h) {
                width = maxSize;
                height = max(32, maxSize * (h / w));
              } else {
                height = maxSize;
                width = max(32, maxSize * (w / h));
              }
            }
            return ImageBubble(
              event,
              width: mediaSize?.width ?? width,
              height: mediaSize?.height ?? height,
              fit: mediaSize == null ? fit : BoxFit.cover,
              inCard: mediaSize != null,
              borderRadius: vibeSticker ? BorderRadius.zero : borderRadius,
              backgroundColor: vibeSticker ? Colors.transparent : null,
              timeline: timeline,
              textColor: textColor,
              // Slideshow of the chat's photos and videos (Google Messages
              // style), opening on this one.
              onTap: () =>
                  VibeMediaViewer.openFromTimeline(context, event, timeline),
            );
          case CuteEventContent.eventType:
            return CuteContent(event);
          case MessageTypes.Audio:
            if (PlatformInfos.isMobile ||
                PlatformInfos.isMacOS ||
                PlatformInfos.isWeb
            // Disabled until https://github.com/bleonard252/just_audio_mpv/issues/3
            // is fixed
            //   || PlatformInfos.isLinux
            ) {
              return AudioPlayerWidget(
                event,
                color: textColor,
                linkColor: linkColor,
                fontSize: fontSize,
              );
            }
            return MessageDownloadContent(
              event,
              textColor: textColor,
              linkColor: linkColor,
            );
          case MessageTypes.Video:
            return EventVideoPlayer(
              event,
              textColor: textColor,
              linkColor: linkColor,
              timeline: timeline,
              size: mediaSize,
            );
          case MessageTypes.File:
            return MessageDownloadContent(
              event,
              textColor: textColor,
              linkColor: linkColor,
            );
          case MessageTypes.Location:
            if (VibeLive.parse(event.content.tryGet<String>('geo_uri')) !=
                null) {
              return VibeLocationCard(
                event: event,
                eventId: event.eventId,
                timeline: timeline,
              );
            }
            continue textmessage;
          case MessageTypes.Text:
          case MessageTypes.Notice:
          case MessageTypes.Emote:
          case MessageTypes.None:
          textmessage:
          default:
            if (event.redacted) {
              return RedactionWidget(
                event: event,
                buttonTextColor: buttonTextColor,
                onInfoTab: onInfoTab,
                fontSize: fontSize,
              );
            }
            var html = AppSettings.renderHtml.value && event.isRichMessage
                ? event.formattedText
                // without the old-style quote other apps put in the text
                : event
                      .calcUnlocalizedBody(hideReply: true)
                      .replaceAll('<', '&lt;')
                      .replaceAll('>', '&gt;');
            if (hideQuote) {
              html = html
                  .replaceFirstMapped(
                    RegExp(
                      r'^(\s*<mx-reply>.*?</mx-reply>)?\s*<blockquote>.*?</blockquote>\s*',
                      dotAll: true,
                    ),
                    (m) => m[1] ?? '',
                  )
                  .replaceFirst(RegExp(r'^(&gt; [^\n]*\n?)+\n*'), '');
            }
            final hideUrl = this.hideUrl;
            if (hideUrl != null) {
              html = VibeLinkPreview.withoutEdge(html, hideUrl);
            }
            if (event.messageType == MessageTypes.Emote) {
              html = '* $html';
            }

            // a Vibe call: the card with Join
            if (VibeCall.info(event) != null) return VibeCallCard(event);

            // only emojis: big, each with its own animation. Tap one for a
            // burst.
            final emojis = event.isRichMessage ||
                    event.messageType == MessageTypes.Emote
                ? null
                : VibeBigEmoji.read(event.body);
            if (emojis != null) {
              return VibeBigEmoji(
                emojis,
                onTap: (ctx, e) => VibeEffects.play(ctx, VibeEffects.forEmoji(e)),
              );
            }

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
              child: HtmlMessage(
                html: html,
                textColor: textColor,
                room: event.room,
                fontSize: VibeTextSize.message,
                linkStyle: TextStyle(
                  color: linkColor,
                  fontSize: VibeTextSize.message,
                  decoration: TextDecoration.underline,
                  decorationColor: linkColor,
                ),
                onOpen: (url) => UrlLauncher(context, url.url).launchUrl(),
                eventId: event.eventId,
                checkboxCheckedEvents: event.aggregatedEvents(
                  timeline,
                  EventCheckboxRoomExtension.relationshipType,
                ),
              ),
            );
        }
      case PollEventContent.startType:
        if (event.redacted) {
          return RedactionWidget(
            event: event,
            buttonTextColor: buttonTextColor,
            onInfoTab: onInfoTab,
            fontSize: fontSize,
          );
        }
        return PollWidget(
          event: event,
          timeline: timeline,
          textColor: textColor,
          linkColor: linkColor,
        );
      case EventTypes.CallInvite:
        return FutureBuilder<User?>(
          future: event.fetchSenderUser(),
          builder: (context, snapshot) {
            return _ButtonContent(
              label: L10n.of(context).startedACall(
                snapshot.data?.calcDisplayname() ??
                    event.senderFromMemoryOrFallback.calcDisplayname(),
              ),
              icon: '📞',
              textColor: buttonTextColor,
              onPressed: () => onInfoTab!(event),
              fontSize: fontSize,
            );
          },
        );
      default:
        return FutureBuilder<User?>(
          future: event.fetchSenderUser(),
          builder: (context, snapshot) {
            return _ButtonContent(
              label: L10n.of(context).userSentUnknownEvent(
                snapshot.data?.calcDisplayname() ??
                    event.senderFromMemoryOrFallback.calcDisplayname(),
                event.type,
              ),
              icon: 'ℹ️',
              textColor: buttonTextColor,
              onPressed: () => onInfoTab!(event),
              fontSize: fontSize,
            );
          },
        );
    }
  }
}

class RedactionWidget extends StatelessWidget {
  const RedactionWidget({
    super.key,
    required this.event,
    required this.buttonTextColor,
    required this.onInfoTab,
    required this.fontSize,
  });

  final Event event;
  final Color buttonTextColor;
  final void Function(Event p1)? onInfoTab;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: event.redactedBecause?.fetchSenderUser(),
      builder: (context, snapshot) {
        final reason = event.redactedBecause?.content.tryGet<String>('reason');
        final redactedBy =
            snapshot.data?.calcDisplayname() ??
            event.redactedBecause?.senderId.localpart ??
            L10n.of(context).user;
        final gone = reason == null
            ? L10n.of(context).redactedBy(redactedBy)
            : L10n.of(context).redactedByBecause(redactedBy, reason);
        if (!AppSettings.vibeEffects.value) {
          return InkWell(
            onTap: onInfoTab == null ? null : () => onInfoTab!(event),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                gone,
                style: TextStyle(
                  fontSize: 14,
                  color: buttonTextColor.withAlpha(180),
                ),
              ),
            ),
          );
        }
        // Vibe: the samurai's sword stays where the message was
        return VibeSwordField(
          label: gone,
          color: buttonTextColor.withAlpha(150),
          onTap: onInfoTab == null ? null : () => onInfoTab!(event),
          fontSize: fontSize,
        );
      },
    );
  }
}

class _ButtonContent extends StatelessWidget {
  final void Function() onPressed;
  final String label;
  final String icon;
  final Color? textColor;
  final double fontSize;

  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.textColor,
    required this.onPressed,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
      child: InkWell(
        onTap: onPressed,
        child: Text(
          '$icon  $label',
          style: TextStyle(color: textColor, fontSize: fontSize),
        ),
      ),
    );
  }
}
