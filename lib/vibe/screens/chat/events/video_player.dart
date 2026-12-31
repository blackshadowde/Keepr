// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_hidden_media.dart';
import 'package:vibe/vibe/vibe_dialog.dart';
import 'dart:math';

import 'package:vibe/config/app_config.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/utils/file_description.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/utils/url_launcher.dart';
import 'package:vibe/widgets/blur_hash.dart';
import 'package:vibe/widgets/mxc_image.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_media_viewer.dart';
import 'package:vibe/vibe/vibe_stable_id.dart';
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:flutter/material.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:matrix/matrix.dart';

import 'package:vibe/vibe/screens/image_viewer/image_viewer.dart';

class EventVideoPlayer extends StatelessWidget {
  final Event event;
  final Timeline? timeline;
  final Color? textColor;
  final Color? linkColor;

  /// In a message's card: this big, and the card writes the caption.
  final Size? size;

  const EventVideoPlayer(
    this.event, {
    this.timeline,
    this.textColor,
    this.linkColor,
    this.size,
    super.key,
  });

  static const String fallbackBlurHash = 'L5H2EC=PM+yV0g-mq.wG9c010J}I';

  @override
  Widget build(BuildContext context) {
    final supportsVideoPlayer = PlatformInfos.supportsVideoPlayer;

    final blurHash =
        (event.infoMap as Map<String, dynamic>).tryGet<String>(
          'xyz.amorgan.blurhash',
        ) ??
        fallbackBlurHash;
    final fileDescription = size == null ? event.fileDescription : null;
    final radius = size == null ? AppConfig.borderRadius : 15.0;
    const maxDimension = 300.0;
    final infoMap = event.content.tryGetMap<String, Object?>('info');
    final videoWidth = infoMap?.tryGet<int>('w') ?? maxDimension;
    final videoHeight = infoMap?.tryGet<int>('h') ?? maxDimension;

    final modifier = max(videoWidth, videoHeight) / maxDimension;
    final width = size?.width ?? videoWidth / modifier;
    final height = size?.height ?? videoHeight / modifier;

    final durationInt = infoMap?.tryGet<int>('duration');
    final duration = durationInt == null
        ? null
        : Duration(milliseconds: durationInt);

    return Column(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        Material(
          color: Colors.black,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            // In a chat: the photo & video slideshow (Google Messages
            // style). Inside the slideshow (no timeline): play it.
            onTap: () => !supportsVideoPlayer
                ? VibeMediaSaver.save(context, event)
                : timeline != null
                ? VibeMediaViewer.openFromTimeline(context, event, timeline)
                : showVibeDialog(
                    context: context,
                    builder: (_) => ImageViewer(
                      event,
                      timeline: timeline,
                      outerContext: context,
                    ),
                  ),
            borderRadius: BorderRadius.circular(radius),
            child: SizedBox(
              width: width,
              height: height,
              child: Hero(
                tag: event.eventId,
                child: Stack(
                  children: [
                    if (event.hasThumbnail &&
                        !event.isHiddenMedia &&
                        AppSettings.showThumbnailsInTimeline.value)
                      MxcImage(
                        event: event,
                        cacheKey: VibeStableId.of(event),
                        cacheName: event.room.id,
                        isThumbnail: true,
                        width: width,
                        height: height,
                        fit: BoxFit.cover,
                        placeholder: (context) => BlurHash(
                          blurhash: blurHash,
                          width: width,
                          height: height,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      BlurHash(
                        blurhash: blurHash,
                        width: width,
                        height: height,
                        fit: BoxFit.cover,
                      ),
                    if (event.isHiddenMedia)
                      const Center(child: VibeHiddenLabel())
                    else
                    Center(
                      child: CircleAvatar(
                        child: supportsVideoPlayer
                            ? const Icon(KeeprIcons.play_arrow)
                            : const Icon(KeeprIcons.file_download),
                      ),
                    ),
                    if (duration != null)
                      Positioned(
                        bottom: 8,
                        left: 16,
                        child: Text(
                          '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                          style: TextStyle(
                            color: Colors.white,
                            backgroundColor: Colors.black.withAlpha(32),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (fileDescription != null && textColor != null && linkColor != null)
          SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Linkify(
                text: fileDescription,
                textScaleFactor: MediaQuery.textScalerOf(context).scale(1),
                style: TextStyle(
                  color: textColor,
                  fontSize: VibeTextSize.message,
                ),
                options: const LinkifyOptions(humanize: false),
                linkStyle: TextStyle(
                  color: linkColor,
                  fontSize: VibeTextSize.message,
                  decoration: TextDecoration.underline,
                  decorationColor: linkColor,
                ),
                onOpen: (url) => UrlLauncher(context, url.url).launchUrl(),
              ),
            ),
          ),
      ],
    );
  }
}
