// SPDX-License-Identifier: AGPL-3.0-or-later

// Customisation and chat settings on the new engine: the same choices as
// today's Keepr, kept in the same place.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/core/core_account.dart';
import 'package:vibe/utils/account_config.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:vibe/vibe/chat/core_typing.dart' show CoreTypingStyle;
import 'package:vibe/vibe/home/core_devices.dart' show coreHeading, corePane;
import 'package:vibe/vibe/home/core_panes.dart';
import 'package:vibe/vibe/home/core_parts.dart';
import 'package:vibe/vibe/vibe_bubble_pick.dart';
import 'package:vibe/vibe/vibe_emoji_sheet.dart';
import 'package:vibe/vibe/vibe_font.dart';
import 'package:vibe/vibe/vibe_media_saver.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_swipe.dart';
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:vibe/vibe/vibe_text_size_preview.dart';
import 'package:vibe/vibe/vibe_theme_picker.dart';
import 'package:vibe/vibe/vibe_theme_reveal.dart';
import 'package:vibe/vibe/vibe_wallpaper.dart';
import 'package:vibe/widgets/theme_builder.dart';

/// Your wallpaper photo, kept with the account.
class CoreWallHost extends VibeWallHost {
  final CoreAccount account;
  CoreWallHost(this.account) {
    unawaited(_load());
  }

  ApplicationAccountConfig _now = const ApplicationAccountConfig();

  @override
  ApplicationAccountConfig get config => _now;

  Future<void> _load() async {
    try {
      final j = await account.kept(
        ApplicationAccountConfigExtension.accountDataKey,
      );
      if (_closed) return;
      _now = ApplicationAccountConfig.fromJson({...?j});
      notifyListeners();
    } catch (_) {
      // no connection: Keepr's own wallpapers still work
    }
  }

  bool _closed = false;
  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  @override
  Future<void> set(ApplicationAccountConfig c) async {
    await account.keep(ApplicationAccountConfigExtension.accountDataKey, {
      ...c.toJson(),
    });
    _now = c;
    if (_closed) return;
    notifyListeners();
    // the open chat asks for it again
    VibeWallpaper.version.value++;
  }

  @override
  Future<Uri> upload(Uint8List bytes, String name) async =>
      Uri.parse(await account.upload(bytes, corePictureKind(bytes)));

  @override
  Widget picture(Uri uri) => _WallPicture(account: account, url: '$uri');
}

class _WallPicture extends StatefulWidget {
  final CoreAccount account;
  final String url;
  const _WallPicture({required this.account, required this.url});

  @override
  State<_WallPicture> createState() => _WallPictureState();
}

class _WallPictureState extends State<_WallPicture> {
  late Future<Uint8List?> _data = _ask();

  Future<Uint8List?> _ask() async {
    try {
      return await widget.account.picture(widget.url, 800);
    } catch (_) {
      return null;
    }
  }

  @override
  void didUpdateWidget(_WallPicture old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _data = _ask();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (_, s) => s.data == null
        ? const SizedBox.expand()
        : Image.memory(s.data!, fit: BoxFit.cover, gaplessPlayback: true),
  );
}

/// One of a few: gives back what was tapped.
Future<String?> corePick(
  BuildContext context,
  String title,
  Map<String, String> some,
  String now,
) => corePane<String>(
  context,
  (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      coreHeading(title),
      VibeCard(
        margin: EdgeInsets.zero,
        children: [
          for (final e in some.entries)
            VibeSettingsRow(
              title: e.value,
              chevron: false,
              trailing: e.key == now
                  ? Icon(
                      Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary,
                    )
                  : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ],
      ),
    ],
  ),
);

class CoreStylePage extends StatefulWidget {
  final CoreAccount account;
  const CoreStylePage({required this.account, super.key});

  static void open(BuildContext context, CoreAccount account) =>
      openCorePage(context, (_) => CoreStylePage(account: account));

  @override
  State<CoreStylePage> createState() => _CoreStylePageState();
}

class _CoreStylePageState extends State<CoreStylePage> {
  late final _wall = CoreWallHost(widget.account);

  static const _theirs = {
    'own': 'Their own colour',
    'theme': "The theme's second colour",
    'plain': 'Plain',
  };

  @override
  void dispose() {
    _wall.dispose();
    super.dispose();
  }

  void _again() {
    if (mounted) setState(() {});
  }

  Future<void> _their() async {
    final to = await corePick(
      context,
      'Their messages',
      _theirs,
      AppSettings.vibeTheirColour.value,
    );
    if (to == null) return;
    await AppSettings.vibeTheirColour.setItem(to);
    _again();
  }

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget on(IconData icon, String title, AppSettings<bool> what) =>
        VibeSwitchRow(
          icon: icon,
          title: title,
          value: what.value,
          onChanged: (v) async {
            await what.setItem(v);
            _again();
          },
        );
    return VibeTitledPage(
      title: 'Customisation',
      children: [
        const VibeModeSwitch(),
        const VibeSectionLabel('Theme'),
        const VibeThemePicker(),
        VibeCard(
          children: [
            if (dark)
              VibeSwitchRow(
                icon: Icons.circle_rounded,
                title: 'Pure black',
                value: tc.pureBlack,
                onChanged: (v) {
                  final size = MediaQuery.sizeOf(context);
                  VibeThemeReveal.run(
                    context,
                    Offset(size.width / 2, size.height / 2),
                    () => tc.setPureBlack(v),
                  );
                },
              ),
            VibeSettingsRow(
              icon: Icons.palette_rounded,
              title: 'Your own theme',
              onTap: () => VibeThemeEditor.open(context),
            ),
          ],
        ),
        const VibeSectionLabel('Glass'),
        const VibeLightRows(),
        const VibeSectionLabel('Messages'),
        VibeBubblePick(onChanged: _again),
        const SizedBox(height: 10),
        VibeCard(
          children: [
            VibeSettingsRow(
              icon: Icons.group_rounded,
              title: 'Their messages',
              value: _theirs[AppSettings.vibeTheirColour.value],
              onTap: _their,
            ),
            ListenableBuilder(
              listenable: Listenable.merge([_wall, VibeWallpaper.version]),
              builder: (context, _) => VibeSettingsRow(
                icon: Icons.image_rounded,
                title: 'Chat wallpaper',
                value: VibeWallpaper.label(_wall.config),
                onTap: () => VibeWallpaperPage.open(context, host: _wall),
              ),
            ),
            if (VibeFont.supported)
              VibeSettingsRow(
                icon: Icons.font_download_rounded,
                title: 'Font',
                value: VibeFont.picked?.name ?? 'Default',
                onTap: () async {
                  await VibeFont.open(context);
                  _again();
                },
              ),
          ],
        ),
        const VibeSectionLabel('Text size'),
        VibeTextSizePreview(
          size: VibeTextSize.value,
          me: (size) => CoreMyPicture(account: widget.account, size: size),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              const Text('A', style: TextStyle(fontSize: 13)),
              Expanded(
                child: VibeNoBackSwipe(
                  child: Slider.adaptive(
                    min: VibeTextSize.min.toDouble(),
                    max: VibeTextSize.max.toDouble(),
                    divisions: VibeTextSize.max - VibeTextSize.min,
                    value: VibeTextSize.value.toDouble(),
                    label: '${VibeTextSize.value}',
                    semanticFormatterCallback: (d) => '${d.round()}',
                    onChanged: (d) async {
                      if (d.round() == VibeTextSize.value) return;
                      await VibeTextSize.set(d.round());
                      _again();
                    },
                  ),
                ),
              ),
              const Text('A', style: TextStyle(fontSize: 24)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        VibeCard(
          children: [
            on(
              Icons.vertical_align_bottom_rounded,
              'Keep the chat you leave docked',
              AppSettings.vibeChatDock,
            ),
            on(
              Icons.animation_rounded,
              'Start-up animation',
              AppSettings.vibeBootIntro,
            ),
            on(
              Icons.vibration_rounded,
              'Haptic feedback',
              AppSettings.vibeHaptics,
            ),
            VibeSettingsRow(
              icon: Icons.more_horiz_rounded,
              title: 'Typing indicator',
              onTap: () => CoreTypingStyle.open(context, widget.account),
            ),
            VibeSettingsRow(
              icon: Icons.pets_rounded,
              title: 'Typing buddy',
              onTap: () => VibeBuddyPage.open(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// How chats behave: only what the new chats follow.
class CoreChatSettingsPage extends StatefulWidget {
  const CoreChatSettingsPage({super.key});

  /// An open chat beside this page follows at once.
  static final changed = ValueNotifier<int>(0);

  static void open(BuildContext context) =>
      openCorePage(context, (_) => const CoreChatSettingsPage());

  @override
  State<CoreChatSettingsPage> createState() => _CoreChatSettingsPageState();
}

class _CoreChatSettingsPageState extends State<CoreChatSettingsPage> {
  static const _twice = {
    'react': 'React',
    'reply': 'Reply',
    'quote': 'Quote part',
    'star': 'Star',
    'copy': 'Copy text',
  };

  @override
  Widget build(BuildContext context) {
    Widget on(
      IconData icon,
      String title,
      AppSettings<bool> what, {
      Future<bool> Function()? ask,
    }) =>
        VibeSwitchRow(
          icon: icon,
          title: title,
          value: what.value,
          onChanged: (v) async {
            if (ask != null && v && !await ask()) return;
            await what.setItem(v);
            CoreChatSettingsPage.changed.value++;
            if (mounted) setState(() {});
          },
        );
    final twice = AppSettings.doubleTapToReact.value;
    final does = AppSettings.doubleTapAction.value;
    return VibeTitledPage(
      title: 'Chats',
      children: [
        VibeCard(
          children: [
            on(
              Icons.data_saver_on_rounded,
              'Low data mode',
              AppSettings.vibeLowData,
            ),
            on(
              Icons.gif_box_rounded,
              'Play GIFs by themselves',
              AppSettings.autoplayImages,
            ),
            if (PlatformInfos.isMobile)
              on(
                Icons.call_rounded,
                'Calls through your server (beta)',
                AppSettings.vibeNativeCalls,
              ),
            if (PlatformInfos.isMobile)
              on(
                Icons.photo_library_rounded,
                'Save media to gallery',
                AppSettings.vibeSaveMedia,
                ask: VibeMediaSaver.requestPermission,
              ),
            on(
              Icons.delete_outline_rounded,
              'Hide deleted messages',
              AppSettings.hideRedactedEvents,
            ),
            on(
              Icons.keyboard_return_rounded,
              'Send with Enter',
              AppSettings.sendOnEnter,
            ),
            on(
              Icons.auto_awesome_rounded,
              'Text stickers while typing',
              AppSettings.vibeTextStickers,
            ),
            on(
              Icons.bubble_chart_rounded,
              'Status bubble in chats',
              AppSettings.vibeStatusBubble,
            ),
            on(
              Icons.more_horiz_rounded,
              'Show when you type',
              AppSettings.sendTypingNotifications,
            ),
          ],
        ),
        const VibeSectionLabel('Double tap a message'),
        VibeCard(
          children: [
            on(
              Icons.touch_app_rounded,
              'Double tap',
              AppSettings.doubleTapToReact,
            ),
            if (twice)
              VibeSettingsRow(
                icon: Icons.bolt_rounded,
                title: 'What it does',
                value: _twice[does] ?? _twice['react'],
                onTap: () async {
                  final to = await corePick(context, 'Double tap', _twice, does);
                  if (to == null) return;
                  await AppSettings.doubleTapAction.setItem(to);
                  if (mounted) setState(() {});
                },
              ),
            if (twice && does == 'react')
              VibeSettingsRow(
                icon: Icons.add_reaction_rounded,
                title: 'Reaction',
                trailing: Text(
                  AppSettings.doubleTapReaction.value,
                  style: const TextStyle(fontSize: 22),
                ),
                onTap: () async {
                  final e = await VibeEmojiSheet.pick(context);
                  if (e == null) return;
                  await AppSettings.doubleTapReaction.setItem(e);
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
