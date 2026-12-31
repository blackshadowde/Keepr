// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:vibe/vibe/vibe_dialog.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/core/core_phone.dart';
import 'package:vibe/vibe/vibe_app_info.dart';
import 'package:vibe/vibe/vibe_core_trial.dart';
import 'package:vibe/vibe/vibe_credits.dart';
import 'package:vibe/vibe/vibe_updater.dart';
import 'package:vibe/vibe/vibe_welcome.dart';
import 'package:vibe/vibe/vibe_whats_new.dart';
import 'package:vibe/vibe/vibe_motion.dart';
import 'package:vibe/config/setting_keys.dart';
import 'package:vibe/vibe/vibe_settings_style.dart';
import 'package:vibe/vibe/vibe_smooth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher_string.dart';

/// iPhone: updates come through AltStore / SideStore from this source.
const _iosSource =
    'https://raw.githubusercontent.com/blackshadowde/Keepr/Vibe/altstore.json';

/// About Vibe, laid out like Vibgram's About: logo, name, tagline, version
/// pill, update status, one blurple button and outlined buttons below.
class VibeAboutPage extends StatefulWidget {
  const VibeAboutPage({super.key});

  @override
  State<VibeAboutPage> createState() => _VibeAboutPageState();
}

class _VibeAboutPageState extends State<VibeAboutPage> {
  String _version = VibeAppInfo.version;
  String _status = '';
  bool _checking = false;

  // tap the version five times for the smoothness checks
  int _taps = 0;
  bool _tools =
      AppSettings.vibeFrameGraph.value || AppSettings.vibeSmoothTouch.value;

  @override
  void initState() {
    super.initState();
    PlatformInfos.getVersion().then((v) {
      if (!mounted) return;
      final clean = v.split(' ').first.split('+').first;
      if (clean.isNotEmpty) setState(() => _version = clean);
      if (PlatformInfos.isIOS) _checkIos();
    }).catchError((_) {});
  }

  /// The newest iPhone build listed in the AltStore / SideStore source.
  Future<void> _checkIos() async {
    try {
      final res = await http.get(Uri.parse(_iosSource));
      final json = jsonDecode(res.body) as Map<String, Object?>;
      final apps = json['apps'] as List;
      final versions = (apps.first as Map)['versions'] as List;
      if (versions.isEmpty) return;
      final latest = (versions.first as Map)['version'] as String;
      if (!mounted) return;
      setState(
        () => _status = VibeUpdater.compare(latest, _version) > 0
            ? 'Keepr $latest is available in AltStore / SideStore'
            : "You're on the latest version",
      );
    } catch (_) {}
  }

  void _openStore(String scheme) => launchUrlString(
    '$scheme://source?url=${Uri.encodeComponent(_iosSource)}',
    mode: LaunchMode.externalApplication,
  );

  Future<void> _check() async {
    // Play build: updates come from the Play Store
    if (VibeUpdater.fromPlay) return VibeUpdater.openPlay();
    if (_checking) return;
    setState(() {
      _checking = true;
      _status = 'Checking…';
    });
    try {
      final r = await VibeUpdater.refresh();
      if (!mounted) return;
      if (r == null) {
        setState(() => _status = "You're on the latest version");
      } else {
        setState(() => _status = 'Keepr ${r.version} is available');
        await VibeUpdater.install(context, r);
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'No connection to GitHub');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Future<void> web(String url) async {
      await launchUrlString(url, mode: LaunchMode.externalApplication);
    }

    return VibeSettingsTheme(
      child: VibeTitledPage(
        title: 'About',
        children: [
          // the app, its version and the check for a newer one
          VibeCard(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            'assets/logo/mini/logo_mini.png',
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 64,
                              height: 64,
                              color: cs.primary,
                              child: Icon(
                                Icons.chat_bubble_rounded,
                                size: 32,
                                color: cs.onPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                VibeAppInfo.name,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: cs.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'A private messenger built on Matrix',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (++_taps >= 5 && !_tools) {
                                setState(() => _tools = true);
                              }
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Version $_version',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topLeft,
                                  child: _status.isEmpty
                                      ? const SizedBox(width: double.infinity)
                                      : Text(
                                          _status,
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.35,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Google Play does the updating by itself
                        if (PlatformInfos.isAndroid && !VibeUpdater.fromPlay) ...[
                          const SizedBox(width: 12),
                          FilledButton(
                            onPressed: _checking ? null : _check,
                            child: const Text('Check'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (PlatformInfos.isIOS)
            VibeSettingsGroup(
              title: 'Updates',
              rows: [
                VibeSettingsRow(
                  icon: Icons.system_update_rounded,
                  title: 'Get updates in SideStore',
                  onTap: () => _openStore('sidestore'),
                ),
                VibeSettingsRow(
                  icon: Icons.system_update_rounded,
                  title: 'Get updates in AltStore',
                  onTap: () => _openStore('altstore'),
                ),
              ],
            ),
          VibeSettingsGroup(
            title: 'Keepr',
            rows: [
              VibeSettingsRow(
                icon: Icons.auto_awesome_rounded,
                title: "What's new",
                onTap: () => VibeTour.open(context),
              ),
              VibeSettingsRow(
                icon: Icons.verified_user_rounded,
                title: 'How Keepr keeps you safe',
                onTap: () => showVibeDialog<void>(
                  context: context,
                  useSafeArea: false,
                  builder: (ctx) => Dialog.fullscreen(
                    child: VibeWelcome(onDone: () => Navigator.of(ctx).pop()),
                  ),
                ),
              ),
            ],
          ),
          VibeSettingsGroup(
            title: 'Project',
            rows: [
              VibeSettingsRow(
                icon: Icons.language_rounded,
                title: 'Website',
                onTap: () => web('https://get-keepr.github.io'),
              ),
              VibeSettingsRow(
                icon: Icons.code_rounded,
                title: 'Source code',
                onTap: () => web(VibeAppInfo.githubUrl),
              ),
              VibeSettingsRow(
                icon: Icons.favorite_rounded,
                title: 'Credits',
                onTap: () => VibeCreditsSheet.show(context),
              ),
              VibeSettingsRow(
                icon: Icons.description_rounded,
                title: 'Open-source licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Keepr',
                  applicationLegalese:
                      'Keepr is free software under the GNU AGPL v3 or later, '
                      'a modified version of FluffyChat by Christian Kußowski '
                      'and contributors.',
                ),
              ),
            ],
          ),
          if (_tools) ...[
            const SizedBox(height: 16),
            VibeCard(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                VibeSwitchRow(
                  icon: Icons.speed_rounded,
                  title: 'Frame timing graph',
                  subtitle:
                      'How long each frame takes, at the top of every '
                      'screen. Red marks are frames that came late',
                  value: VibeSmooth.graph.value,
                  onChanged: (v) async {
                    await VibeSmooth.setGraph(v);
                    if (mounted) setState(() {});
                  },
                ),
                VibeSwitchRow(
                  icon: Icons.touch_app_rounded,
                  title: 'Smooth touch',
                  subtitle:
                      "Evens out your finger's path to the screen's frames. "
                      'Try it if scrolling judders; it follows a few '
                      'milliseconds behind',
                  value: AppSettings.vibeSmoothTouch.value,
                  onChanged: (v) async {
                    await VibeSmooth.setTouch(v);
                    if (mounted) setState(() {});
                  },
                ),
                if (CorePhone.able)
                  VibeSettingsRow(
                    icon: Icons.bolt_rounded,
                    title: 'Try the new engine',
                    onTap: () => VibeCoreTrialPage.open(context),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
            'Free software based on FluffyChat (GNU AGPL v3).\n'
            'Your messages are end-to-end encrypted and the keys stay on your devices.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
          ),
        ],
      ),
    );
  }
}
