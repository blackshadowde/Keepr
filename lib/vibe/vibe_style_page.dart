// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/vibe_look_pick.dart';
import 'package:vibe/vibe/vibe_classic.dart';
import 'package:vibe/vibe/keepr_icons.dart';
import 'package:vibe/vibe/vibe_light.dart';
import 'package:vibe/vibe/vibe_font.dart';
import 'package:vibe/vibe/buddy/vibe_buddy.dart';
import 'package:file_picker/file_picker.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_typing_style.dart';
import 'package:vibe/utils/account_config.dart';
import 'package:vibe/utils/file_selector.dart';
import 'package:vibe/widgets/future_loading_dialog.dart';
import 'package:vibe/widgets/theme_builder.dart';
import 'package:vibe/vibe/vibe_text_size.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart' show Client;
import 'package:vibe/widgets/matrix.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_theme_picker.dart';
import 'package:vibe/vibe/vibe_theme_reveal.dart';
import 'package:vibe/vibe/vibe_bubble_pick.dart';
import 'package:vibe/vibe/vibe_wallpaper.dart';
import 'package:vibe/config/themes.dart';
import 'package:vibe/widgets/settings_switch_list_tile.dart';
import 'package:vibe/vibe/vibe_text_size_preview.dart';
import 'package:vibe/vibe/vibe_swipe.dart';

class VibeStylePage extends StatefulWidget {
  const VibeStylePage({super.key});

  @override
  _VibeStylePageState createState() => _VibeStylePageState();
}

class _VibeStylePageState extends State<VibeStylePage> {
  void setChatColor(Color? color) {
    AppSettings.colorSchemeSeedInt.setItem(
      color?.toARGB32() ?? AppSettings.colorSchemeSeedInt.defaultValue,
    );
    ThemeController.of(context).setPrimaryColor(color);
  }

  Future<void> setWallpaper() async {
    final client = Matrix.of(context).client;
    final picked = await selectFiles(context, type: FileType.image);
    final pickedFile = picked.firstOrNull;
    if (pickedFile == null) return;
    if (!mounted) return;

    await showFutureLoadingDialog(
      context: context,
      future: () async {
        final url = await client.uploadContent(
          await pickedFile.readAsBytes(),
          filename: pickedFile.name,
        );
        await client.updateApplicationAccountConfig(
          ApplicationAccountConfig(wallpaperUrl: url),
        );
      },
    );
  }

  double get wallpaperOpacity =>
      _wallpaperOpacity ??
      Matrix.of(context).client.applicationAccountConfig.wallpaperOpacity ??
      0.5;

  double? _wallpaperOpacity;

  Future<void> saveWallpaperOpacity(double opacity) async {
    final client = Matrix.of(context).client;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => client.updateApplicationAccountConfig(
        ApplicationAccountConfig(wallpaperOpacity: opacity),
      ),
    );
    if (result.isValue) return;

    setState(() {
      _wallpaperOpacity = client.applicationAccountConfig.wallpaperOpacity;
    });
  }

  void updateWallpaperOpacity(double opacity) {
    setState(() {
      _wallpaperOpacity = opacity;
    });
  }

  double get wallpaperBlur =>
      _wallpaperBlur ??
      Matrix.of(context).client.applicationAccountConfig.wallpaperBlur ??
      0.5;
  double? _wallpaperBlur;

  Future<void> saveWallpaperBlur(double blur) async {
    final client = Matrix.of(context).client;
    final result = await showFutureLoadingDialog(
      context: context,
      future: () => client.updateApplicationAccountConfig(
        ApplicationAccountConfig(wallpaperBlur: blur),
      ),
    );
    if (result.isValue) return;

    setState(() {
      _wallpaperBlur = client.applicationAccountConfig.wallpaperBlur;
    });
  }

  void updateWallpaperBlur(double blur) {
    setState(() {
      _wallpaperBlur = blur;
    });
  }

  void deleteChatWallpaper() => showFutureLoadingDialog(
    context: context,
    future: () => Matrix.of(context).client.setApplicationAccountConfig(
      const ApplicationAccountConfig(wallpaperUrl: null, wallpaperBlur: null),
    ),
  );

  ThemeMode get currentTheme => ThemeController.of(context).themeMode;
  Color? get currentColor => ThemeController.of(context).primaryColor;

  void switchTheme(ThemeMode? newTheme) {
    if (newTheme == null) return;
    switch (newTheme) {
      case ThemeMode.light:
        ThemeController.of(context).setThemeMode(ThemeMode.light);
        break;
      case ThemeMode.dark:
        ThemeController.of(context).setThemeMode(ThemeMode.dark);
        break;
      case ThemeMode.system:
        ThemeController.of(context).setThemeMode(ThemeMode.system);
        break;
    }
    setState(() {});
  }

  Future<void> changeFontSizeFactor(double d) async {
    await AppSettings.fontSizeFactor.setItem(d);
    setState(() {});
  }

  Future<void> changeTextSize(int size) async {
    if (size == VibeTextSize.value) return;
    await VibeTextSize.set(size);
    setState(() {});
  }

  static String _theirLabel(String v) => switch (v) {
    'theme' => "In the theme's second colour",
    'plain' => 'Plain',
    _ => 'In their own colour',
  };

  /// Their messages: their own colour, the theme's second colour, or plain.
  Future<void> pickTheirColour() async {
    final now = AppSettings.vibeTheirColour.value;
    final pick = await showVibeSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (v, icon, title, sub) in const [
                (
                  'own',
                  KeeprIcons.palette,
                  'Their own colour',
                  'Each person in a soft tone of the colour of their name',
                ),
                (
                  'theme',
                  KeeprIcons.format_color_fill,
                  "The theme's second colour",
                  'Everyone in the same colour from the theme',
                ),
                ('plain', KeeprIcons.crop_square, 'Plain', 'A quiet grey'),
              ])
                VibeSettingsRow(
                  icon: icon,
                  title: title,
                  subtitle: sub,
                  wrap: true,
                  trailing: v == now
                      ? Icon(
                          KeeprIcons.check,
                          color: Theme.of(c).colorScheme.primary,
                        )
                      : const SizedBox(width: 24),
                  onTap: () => Navigator.of(c).pop(v),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick == null || pick == now) return;
    await AppSettings.vibeTheirColour.setItem(pick);
    if (mounted) setState(() {});
  }

  /// A wallpaper is set: pick another picture or remove it.
  Future<void> wallpaperSheet() async {
    final pick = await showVibeSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.image,
                title: 'Pick another picture',
                chevron: false,
                onTap: () => Navigator.of(c).pop('pick'),
              ),
              VibeSettingsRow(
                icon: KeeprIcons.delete_outline,
                title: 'Remove the wallpaper',
                color: Theme.of(c).colorScheme.error,
                chevron: false,
                onTap: () => Navigator.of(c).pop('remove'),
              ),
            ],
          ),
        ),
      ),
    );
    if (pick == 'pick') {
      await setWallpaper();
    } else if (pick == 'remove') {
      deleteChatWallpaper();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 760;
      final page = _page(context, wide);
      if (!wide) return page;
      // on a big screen the preview stays beside the choices
      return ColoredBox(
        color: VibeSettingsStyle.page(context),
        child: Row(
          children: [
            Expanded(child: page),
            SizedBox(
              width: 340,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 76, 20, 20),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: _LivePreview(
                    client: Matrix.of(context).client,
                    size: VibeTextSize.value,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _page(BuildContext context, bool wide) {
    final client = Matrix.of(context).client;
    final tc = ThemeController.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final classic = VibeClassic.on;
    void again() {
      if (mounted) setState(() {});
    }

    return VibeTitledPage(
      title: 'Look',
      leading: !VibeThemes.isColumnMode(context),
      children: [
        VibeStylePick(
          onPick: (classic) async {
            await VibeClassic.choose(context, classic);
            again();
          },
        ),
        const SizedBox(height: 16),
        // Light, Dark or Auto, then the themes as cards
        const VibeModeSwitch(),
        if (classic) ...[
          const VibeSectionLabel('Your colour'),
          VibeColourPick(
            now: tc.theme,
            onPick: (c) async {
              await tc.setTheme(VibeClassicTheme.idOf(c));
              again();
            },
          ),
        ] else ...[
          const VibeSectionLabel('Theme'),
          const VibeThemePicker(),
        ],
        VibeCard(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            if (dark)
              VibeSwitchRow(
                icon: KeeprIcons.circle,
                title: 'Pure black',
                subtitle: 'Black backgrounds in dark mode',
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
            if (!classic)
              VibeSettingsRow(
              icon: KeeprIcons.palette,
              title: 'Your own theme',
              subtitle: 'Pick one colour, Keepr makes the rest',
              onTap: () => VibeThemeEditor.open(context),
            ),
          ],
        ),
        if (classic) VibePersonality(onChanged: again),
        if (!classic || VibeClassic.hasGlass) ...[
          const VibeSectionLabel('Glass'),
          const VibeLightRows(),
        ],
        const VibeSectionLabel('Messages'),
        // one card for messages in a row, or a bubble each
        VibeBubblePick(onChanged: () => setState(() {})),
        const SizedBox(height: 10),
        StreamBuilder(
          stream: client.onSync.stream.where(
            (syncUpdate) =>
                syncUpdate.accountData?.any(
                  (accountData) =>
                      accountData.type ==
                      ApplicationAccountConfigExtension.accountDataKey,
                ) ??
                false,
          ),
          builder: (context, snapshot) {
            final wallpaper = VibeWallpaper.label(
              client.applicationAccountConfig,
            );
            return VibeCard(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                // classic has one switch for it, above
                if (!classic)
                  VibeSettingsRow(
                  icon: KeeprIcons.group,
                  title: 'Their messages',
                  subtitle: _theirLabel(AppSettings.vibeTheirColour.value),
                  onTap: pickTheirColour,
                ),
                // Keepr's own wallpapers, or your photo
                VibeSettingsRow(
                  icon: KeeprIcons.image,
                  title: 'Chat wallpaper',
                  subtitle: "Keepr's own, or your photo",
                  value: wallpaper,
                  onTap: () async {
                    await VibeWallpaperPage.open(context);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            );
          },
        ),
        if (VibeFont.supported) ...[
          const SizedBox(height: 12),
          VibeCard(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              VibeSettingsRow(
                icon: KeeprIcons.font_download,
                title: 'Font',
                value: VibeFont.picked?.name ?? 'Default',
                onTap: () async {
                  await VibeFont.open(context);
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        VibeGroups(
          children: [
            // Looks exactly like a Keepr chat.
            if (!wide) VibeTextSizePreview(size: VibeTextSize.value),
            // Telegram's Text size: 12–30, default 16; only message text
            // changes (names and times keep their size).
            ListTile(
              title: const Text('Text size'),
              trailing: Text(
                '${VibeTextSize.value}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Text('A', style: TextStyle(fontSize: 13)),
                  Expanded(
                    child: VibeNoBackSwipe(child: Slider.adaptive(
                      min: VibeTextSize.min.toDouble(),
                      max: VibeTextSize.max.toDouble(),
                      divisions: VibeTextSize.max - VibeTextSize.min,
                      value: VibeTextSize.value.toDouble(),
                      label: '${VibeTextSize.value}',
                      semanticFormatterCallback: (d) => '${d.round()}',
                      onChanged: (d) => changeTextSize(d.round()),
                    )),
                  ),
                  const Text('A', style: TextStyle(fontSize: 24)),
                ],
              ),
            ),
            SettingsSwitchListTile.adaptive(
              title: 'Haptic feedback',
              subtitle: 'Vibrate gently on taps, menus and reactions',
              setting: AppSettings.vibeHaptics,
            ),
            // (no "New" pill here: it covered the switch; the tour shows it)
            SettingsSwitchListTile.adaptive(
              title: 'Keep the chat you leave docked',
              subtitle:
                  'Opening another chat from the top pill, or pulling a '
                  'chat\'s name down, keeps it in a strip under the text box',
              setting: AppSettings.vibeChatDock,
            ),
            SettingsSwitchListTile.adaptive(
              title: 'Start-up animation',
              subtitle:
                  'Your chats slide in one after another when Keepr opens '
                  'or comes back after a few minutes',
              setting: AppSettings.vibeBootIntro,
            ),
            ListTile(
              leading: const Icon(KeeprIcons.more_horiz),
              title: const Text('Typing indicator'),
              subtitle: const Text('What people see while you type'),
              trailing: const Icon(KeeprIcons.chevron_right),
              onTap: () => VibeTypingStylePage.open(context),
            ),
            ListTile(
              leading: const Icon(KeeprIcons.pets),
              title: const Text('Typing buddy'),
              subtitle: const Text('Bujji: outfits, on or off'),
              trailing: const Icon(KeeprIcons.chevron_right),
              onTap: () => VibeBuddyPage.open(context),
            ),

          ],
        ),
      ],
    );
  }
}

/// The chat as it looks now, on its wallpaper, beside the choices.
class _LivePreview extends StatelessWidget {
  final Client client;
  final int size;
  const _LivePreview({required this.client, required this.size});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: VibeWallpaper.version,
    builder: (context, _, _) {
      final config = client.applicationAccountConfig;
      final cs = Theme.of(context).colorScheme;
      return ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: ColoredBox(
          color: cs.surfaceContainerLowest,
          child: Stack(
            children: [
              Positioned.fill(
                child: VibeWallpaper.painted
                    ? const VibeWallpaperPaint()
                    : VibeWallpaper.photo(config)
                    ? VibeWallpaperPhoto(
                        uri: config.wallpaperUrl!,
                        opacity: config.wallpaperOpacity ?? 0.5,
                        blur: config.wallpaperBlur ?? 3.0,
                        width: 320,
                        height: 460,
                      )
                    : const SizedBox.shrink(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 150, 0, 20),
                child: VibeTextSizePreview(size: size, bare: true),
              ),
            ],
          ),
        ),
      );
    },
  );
}
