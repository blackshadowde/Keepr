// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/widgets/avatar.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

class CallTile extends StatelessWidget {
  final lk.TrackPublication<lk.VideoTrack>? video;
  final lk.TrackPublication<lk.AudioTrack>? audio;
  final User user;
  final EdgeInsets? margin;
  final VoidCallback? onTap;
  final lk.VideoViewFit fit;
  final double width, height;
  final bool handRaised, connected, isSpeaking;

  const CallTile({
    super.key,
    this.video,
    this.audio,
    this.width = 256.0,
    this.height = 256.0,
    required this.user,
    required this.onTap,
    this.handRaised = false,
    this.fit = lk.VideoViewFit.cover,
    this.margin,
    required this.connected,
    required this.isSpeaking,
  });

  @override
  Widget build(BuildContext context) {
    final video = this.video?.track;
    final theme = Theme.of(context);
    final borderWidth = isSpeaking ? 5.0 : 1.0;

    return SizedBox(
      width: width,
      height: height,
      child: AnimatedContainer(
        margin: margin,
        duration: VibeThemes.animationDuration,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          border: BoxBorder.all(
            color: isSpeaking
                ? theme.colorScheme.primaryFixedDim
                : theme.colorScheme.surfaceContainerHighest,
            width: borderWidth,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
          borderRadius: BorderRadius.circular(AppConfig.borderRadius),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppConfig.borderRadius),
          child: Stack(
            children: [
              video != null && !video.muted
                  ? lk.VideoTrackRenderer(video, fit: fit)
                  // no video: their picture big, as a rounded square
                  : LayoutBuilder(
                      builder: (context, c) {
                        final size = (c.biggest.shortestSide * .5).clamp(
                          64.0,
                          200.0,
                        );
                        return Center(
                          child: Avatar(
                            size: size,
                            borderRadius: BorderRadius.circular(size * .26),
                            mxContent: user.avatarUrl,
                            name: user.calcDisplayname(),
                          ),
                        );
                      },
                    ),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                ),
              ),
              if (handRaised)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    borderRadius: BorderRadius.circular(32),
                    color: Theme.of(context).colorScheme.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Icon(
                        KeeprIcons.front_hand,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 8,
                left: 8,
                child: Material(
                  elevation: theme.appBarTheme.elevation ?? 4,
                  shadowColor: theme.appBarTheme.shadowColor,
                  borderRadius: BorderRadius.circular(7),
                  color: Theme.of(
                    context,
                  ).colorScheme.surfaceBright.withAlpha(230),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.0,
                      vertical: 2.0,
                    ),
                    child: Row(
                      mainAxisSize: .min,
                      spacing: 4,
                      children: [
                        if (audio != null)
                          Icon(
                            audio?.muted == false ? KeeprIcons.mic : KeeprIcons.mic_off,
                            size: 12,
                          ),
                        if (this.video?.isScreenShare == true)
                          Icon(KeeprIcons.screen_share, size: 12),
                        Text(
                          user.calcDisplayname(),
                          maxLines: 1,
                          style: TextStyle(fontSize: 12),
                        ),
                        if (!connected)
                          Icon(KeeprIcons.portable_wifi_off, size: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
