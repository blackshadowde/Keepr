// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:async/async.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:managed_configurations/managed_configurations.dart';
import 'package:matrix/matrix_api_lite/utils/logs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Push gateway for Firebase pushes. Vibe no longer uses one (Android has its
/// own connection or ntfy), so it's empty unless a build sets
/// VIBE_PUSH_GATEWAY.
const String _vibeGateway = String.fromEnvironment('VIBE_PUSH_GATEWAY');

/// The gateway older Vibe versions registered; only used to remove those
/// registrations from the Matrix server.
const String vibeLegacyGateway =
    'https://summer-brook-a863.ashishboddu940.workers.dev/_matrix/push/v1/notify';

enum AppSettings<T> {
  textMessageMaxLength<int>('textMessageMaxLength', 16384),

  /// Max lines for unselected HTML/text bubbles; 0 = unlimited (no fade).
  messagePreviewMaxLines<int>('chat.keepr.message_preview_max_lines', 25),
  audioRecordingNumChannels<int>('audioRecordingNumChannels', 1),
  audioRecordingAutoGain<bool>('audioRecordingAutoGain', true),
  audioRecordingEchoCancel<bool>('audioRecordingEchoCancel', false),
  audioRecordingNoiseSuppress<bool>('audioRecordingNoiseSuppress', true),
  audioRecordingBitRate<int>('audioRecordingBitRate', 64000),
  audioRecordingSamplingRate<int>('audioRecordingSamplingRate', 44100),
  showNoGoogle<bool>('chat.keepr.show_no_google', false),
  unifiedPushRegistered<bool>('chat.keepr.unifiedpush.registered', false),
  unifiedPushEndpoint<String>('chat.keepr.unifiedpush.endpoint', ''),
  pushNotificationsGatewayUrl<String>(
    'pushNotificationsGatewayUrl',
    _vibeGateway,
  ),
  pushNotificationsPusherFormat<String>(
    'pushNotificationsPusherFormat',
    'event_id_only',
  ),
  renderHtml<bool>('chat.keepr.renderHtml', true),
  fontSizeFactor<double>('chat.keepr.font_size_factor', 1.0),
  // Telegram-style chat text size 12–30 (0 = not set yet: use the factor).
  vibeTextSize<int>('chat.keepr.text_size', 0),
  hideRedactedEvents<bool>('chat.keepr.hideRedactedEvents', false),
  hideUnknownEvents<bool>('chat.keepr.hideUnknownEvents', true),
  autoplayImages<bool>('chat.keepr.autoplay_images', true),
  sendTypingNotifications<bool>('chat.keepr.send_typing_notifications', true),
  sendPublicReadReceipts<bool>('chat.keepr.send_public_read_receipts', true),
  swipeRightToLeftToReply<bool>('chat.keepr.swipeRightToLeftToReply', true),
  sendOnEnter<bool>('chat.keepr.send_on_enter', false),
  displayNavigationRail<bool>('chat.keepr.display_navigation_rail', false),
  experimentalVoip<bool>('chat.keepr.experimental_voip', false),
  // Keys go only to your cross-signed (verified) devices, like Element
  shareKeysWith<String>('chat.keepr.share_keys_with_3', 'crossVerified'),
  noEncryptionWarningShown<bool>(
    'chat.keepr.no_encryption_warning_shown',
    false,
  ),
  displayChatDetailsColumn('chat.keepr.display_chat_details_column', false),
  // AppConfig-mirrored settings
  applicationName<String>('chat.keepr.application_name', 'Keepr'),
  defaultHomeserver<String>(
    'chat.keepr.default_homeserver',
    'matrix.unredacted.org',
  ),
  // colorSchemeSeed stored as ARGB int
  colorSchemeSeedInt<int>('chat.keepr.color_scheme_seed', 0xFF5865F2),
  emojiSuggestionLocale<String>('emoji_suggestion_locale', ''),
  enableSoftLogout<bool>('chat.keepr.enable_soft_logout', true),
  enableMatrixNativeOIDC<bool>('chat.keepr.enable_matrix_native_oidc', true),
  presetHomeserver<String>('chat.keepr.preset_homeserver', ''),
  welcomeText<String>('chat.keepr.welcome_text', ''),
  website<String>('chat.keepr.website_url', 'https://get-keepr.github.io'),
  logoUrl<String>(
    'chat.keepr.logo_url',
    'https://get-keepr.github.io/assets/icon.png',
  ),
  privacyPolicy<String>(
    'chat.keepr.privacy_policy_url',
    'https://matrix.org/legal/privacy-notice/',
  ),
  tos<String>('chat.keepr.tos_url', 'https://matrix.org/legal/terms-and-conditions/'),
  // seconds a message keeps trying while there's no connection: two days
  sendTimelineEventTimeout<int>('chat.keepr.send_timeline_event_timeout', 172800),
  webNotificationSound<bool>('chat.keepr.web_notification_sound', true),
  chatFilter<String>('chat.keepr.chat_filter', 'allChats'),
  hideRoomsInSpaces<bool>('chat.keepr.hideRoomsInSpaces', false),
  showThumbnailsInTimeline<bool>('chat.keepr.showThumbnailsInTimeline', true),
  vibeHaptics<bool>('chat.keepr.haptics', true),
  // Opening another chat from the pill (or pulling the top bar down) keeps the
  // chat you were in docked under the text box
  vibeChatDock<bool>('chat.keepr.chat_dock', true),
  // The home screen builds itself when Keepr starts or comes back after a while
  vibeBootIntro<bool>('chat.keepr.boot_intro', true),
  // Muted chats still pop up (notifications, the top pill, side pictures)
  vibeMutedPopups<bool>('chat.keepr.muted_popups', false),
  // Notifications show only the app name and "New message" (no names, text or pictures)
  vibeHideNotificationContent<bool>('chat.keepr.notification_privacy', false),
  // Their messages: 'own' (each person's own colour), 'theme' (the theme's
  // second colour) or 'plain'
  vibeTheirColour<String>('chat.keepr.their_colour', 'own'),
  // the classic style, and the playful effects over a chat
  vibeClassic<bool>('chat.keepr.classic', false),
  vibeEffects<bool>('chat.keepr.effects', true),
  // each message in a bubble of its own, instead of one card per run
  vibeBubbles<bool>('chat.keepr.bubbles', false),
  // chat wallpaper: 'photo' (yours, when set), 'none', or one of Keepr's own
  vibeWallpaper<String>('chat.keepr.wallpaper', 'photo'),
  vibeWallpaperPattern<double>('chat.keepr.wallpaper_pattern', 0.55),
  vibeWallpaperMotion<bool>('chat.keepr.wallpaper_motion', false),
  vibeWallpaperMotionAmount<double>('chat.keepr.wallpaper_motion_amount', 0.5),
  // glass (Customisation): how much shines through cards and panes, and how
  // strong the light behind the pages is, in percent
  vibeSeeThrough<int>('chat.keepr.see_through', 70),
  vibePageLight<int>('chat.keepr.page_light', 70),
  // how much of the theme's colour is in pages and cards, in percent
  vibePageColour<int>('chat.keepr.page_colour', 100),
  // smoothness checks (About): frame timing graph, smooth touch
  vibeFrameGraph<bool>('chat.keepr.frame_graph', false),
  vibeSmoothTouch<bool>('chat.keepr.smooth_touch', false),
  // Glass look: palette ('wallbash' = from the wallpaper), the processed
  // (blurred) wallpaper file and the colour picked from it
  vibeGlassPalette<String>('chat.keepr.glass_palette', 'wallbash'),
  vibeGlassWallpaper<String>('chat.keepr.glass_wallpaper', ''),
  vibeGlassSeed<int>('chat.keepr.glass_seed', 0xFF7AA2F7),
  // Glass look: take the palette from Hypr Launcher when it's installed
  vibeGlassFollowLauncher<bool>('chat.keepr.glass_follow_launcher', true),
  // Glass look, experimental: sharp wallpaper, frosted panes with edges
  vibeGlassGlossy<bool>('chat.keepr.glass_glossy', false),
  vibeSaveMedia<bool>('chat.keepr.save_media', false),
  vibeStatusBubble<bool>('chat.keepr.status_bubble', true),
  vibeLowData<bool>('chat.keepr.low_data', false),
  // notification sound: keepr_chime, keepr_pop, keepr_bell, keepr_pluck,
  // system or silent
  vibeNotificationSound<String>('chat.keepr.notification_sound', 'keepr_chime'),
  // sound pack for calls, messages and web notifications, and the two
  // message sounds
  vibeSoundPack<String>('chat.keepr.sound_pack', 'glass'),
  // Android: no screenshots or screen recording of Keepr (read natively too)
  vibeBlockScreenshots<bool>('chat.keepr.block_screenshots', false),
  // the version of the terms this person accepted (0: not yet)
  vibeTermsAccepted<int>('chat.keepr.terms_accepted', 0),
  vibePqDirect<bool>('chat.keepr.pq_direct', true),
  vibeSentSound<bool>('chat.keepr.sent_sound', true),
  vibeReceivedSound<bool>('chat.keepr.received_sound', true),
  // Hike-style text stickers above the text box while typing
  vibeTextStickers<bool>('chat.keepr.text_stickers', true),
  vibeLinkPreviews<bool>('chat.keepr.link_previews', true),
  // in encrypted chats the server would see the link: off unless chosen
  vibeLinkPreviewsEncrypted<bool>('chat.keepr.link_previews_encrypted', false),
  // status shows the song playing in any music app (Android)
  vibeNowPlaying<bool>('chat.keepr.now_playing', false),
  vibeNowPlayingPrev<String>('chat.keepr.now_playing_prev', ''),
  // strict encryption: new chats start with it, intro shown once
  vibeStrictNew<bool>('chat.keepr.strict_new', true),
  vibeStrictIntro<bool>('chat.keepr.strict_intro', false),
  // 'direct' (own connection, like Vibgram - default), 'standard' (Firebase
  // via the Worker) or 'builtin' (ntfy, no Google)
  vibePushMode<String>('chat.keepr.push_mode', 'direct'),
  vibeDirectBatteryAsked<bool>('chat.keepr.direct_battery_asked', false),
  // last time Vibe asked to be let run in the background (ms since epoch)
  vibeBatteryAskedAt<int>('chat.keepr.battery_asked_at', 0),
  // Privacy: hide online / last seen; who sees my status and local time
  // ('everyone', 'picked' or 'nobody'); picked = comma-separated user ids.
  vibeHidePresence<bool>('chat.keepr.hide_presence', false),
  vibeStatusAudience<String>('chat.keepr.status_audience', 'everyone'),
  vibeStatusAllowed<String>('chat.keepr.status_allowed', ''),
  vibeMyStatus<String>('chat.keepr.my_status', ''),
  // Chat backups: auto backup 'off', 'daily' or 'weekly'.
  vibeAutoBackup<String>('chat.keepr.auto_backup', 'off'),
  vibeLastAutoBackup<int>('chat.keepr.last_auto_backup', 0),
  vibeAutoBackupResult<String>('chat.keepr.auto_backup_result', ''),
  // Sticker packs hidden from the sticker tray (names, one per line)
  vibeHiddenStickerPacks<String>('chat.keepr.hidden_sticker_packs', ''),
  // Element Call server for calls ('' = the default, call.element.io)
  vibeCallServer<String>('chat.keepr.call_server', ''),
  // native (LiveKit) calls when the server offers them; Element Call when off
  vibeNativeCalls<bool>('chat.keepr.native_calls', false),
  // street names under the location pin, looked up with Photon (off: only
  // the coordinates; the spot never leaves the phone for a name)
  vibeMapNames<bool>('chat.keepr.map_names', false),
  // what Bujji does on its own: lively (wanders, brings things), calm
  // (brings things, stays on the text box) or off
  vibeBujjiLife<String>('chat.keepr.bujji_life', 'lively'),
  // a LiveKit service to use when the server doesn't name one (empty: none)
  fallbackLiveKitInstance<String>('chat.keepr.fallback_live_kit_instance', ''),
  // Where automatic backups go when picked (Google Drive file), '' = this phone
  vibeBackupCloudUri<String>('chat.keepr.backup_cloud_uri', ''),
  vibeNtfyTopic<String>('chat.keepr.ntfy_topic', ''),
  vibeNtfyLastId<String>('chat.keepr.ntfy_last_id', ''),
  // Days to keep downloaded media on this phone. 0 = forever.
  vibeKeepMediaDays<int>('chat.keepr.keep_media_days', 0),
  // Media cache limit in MB on this phone. 0 = no limit.
  vibeCacheLimitMb<int>('chat.keepr.cache_limit_mb', 0),
  // Decoded pictures kept in memory while Vibe runs (MB).
  vibeMemoryCacheMb<int>('chat.keepr.memory_cache_mb', 256),
  // Group tag shown next to my name in groups (room id, '' = none)
  vibeGroupTag<String>('chat.keepr.group_tag', ''),
  // Web: sign out when the browser closes (shared computers)
  vibeWebSessionOnly<bool>('chat.keepr.web_session_only', false),
  doubleTapToReact<bool>('chat.keepr.double_tap_to_react', false),
  doubleTapReaction<String>('chat.keepr.double_tap_reaction', '❤️'),
  // what a double tap does: react, reply, quote, star or copy
  doubleTapAction<String>('chat.keepr.double_tap_action', 'react'),
  benchmarksInLogs<bool>('chat.keepr.benchmarks_in_logs', false);

  final String key;
  final T _defaultValue;

  const AppSettings(this.key, this._defaultValue);

  static SharedPreferences get store => _store!;
  static SharedPreferences? _store;

  /// Presets from a company's device management (MDM), by setting name.
  static Map<String, Object?>? _managed;

  T get defaultValue {
    final managed = _managed?[name];
    if (managed is T) return managed;
    return _defaultValue;
  }

  static Future<void> reset({bool loadWebConfigFile = true}) async {
    // only these settings: signed-in accounts and everything else stay
    for (final setting in AppSettings.values) {
      await AppSettings.store.remove(setting.key);
    }
    await init(loadWebConfigFile: loadWebConfigFile);
  }

  static Future<SharedPreferences> init({bool loadWebConfigFile = true}) async {
    if (AppSettings._store != null) return AppSettings.store;

    final store = AppSettings._store = await SharedPreferences.getInstance();

    // Settings used to be saved as 'chat.fluffy.*': carry them over once.
    for (final setting in AppSettings.values) {
      if (!setting.key.startsWith('chat.keepr.')) continue;
      final oldKey = 'chat.fluffy.${setting.key.substring(10)}';
      final oldValue = store.get(oldKey);
      if (oldValue == null) continue;
      if (store.get(setting.key) == null) {
        if (oldValue is bool) await store.setBool(setting.key, oldValue);
        if (oldValue is int) await store.setInt(setting.key, oldValue);
        if (oldValue is double) await store.setDouble(setting.key, oldValue);
        if (oldValue is String) await store.setString(setting.key, oldValue);
        if (oldValue is List<String>) {
          await store.setStringList(setting.key, oldValue);
        }
      }
      await store.remove(oldKey);
    }

    // Migrate wrong datatype for fontSizeFactor
    final fontSizeFactorString = Result(
      () => store.getString(AppSettings.fontSizeFactor.key),
    ).asValue?.value;
    if (fontSizeFactorString != null) {
      Logs().i('Migrate wrong datatype for fontSizeFactor!');
      await store.remove(AppSettings.fontSizeFactor.key);
      final fontSizeFactor = double.tryParse(fontSizeFactorString);
      if (fontSizeFactor != null) {
        await store.setDouble(AppSettings.fontSizeFactor.key, fontSizeFactor);
      }
    }

    if (store.getBool(AppSettings.sendOnEnter.key) == null) {
      await store.setBool(AppSettings.sendOnEnter.key, !PlatformInfos.isMobile);
    }
    if (store.getBool(AppSettings.doubleTapToReact.key) == null) {
      await store.setBool(
        AppSettings.doubleTapToReact.key,
        PlatformInfos.isMobile,
      );
    }
    // presets from device management (MDM)
    if (PlatformInfos.isMobile) {
      try {
        _managed = await ManagedConfigurations().getManagedConfigurations;
      } catch (e) {
        Logs().v('[ConfigLoader] no managed configuration', e);
      }
    }
    if (kIsWeb && loadWebConfigFile) {
      try {
        final configJsonString = utf8.decode(
          (await http.get(Uri.parse('config.json'))).bodyBytes,
        );
        final configJson =
            json.decode(configJsonString) as Map<String, Object?>;
        for (final setting in AppSettings.values) {
          if (store.get(setting.key) != null) continue;
          final configValue = configJson[setting.name];
          if (configValue == null) continue;
          if (configValue is bool) {
            await store.setBool(setting.key, configValue);
          }
          if (configValue is String) {
            await store.setString(setting.key, configValue);
          }
          if (configValue is int) {
            await store.setInt(setting.key, configValue);
          }
          if (configValue is double) {
            await store.setDouble(setting.key, configValue);
          }
        }
      } on FormatException catch (_) {
        Logs().v('[ConfigLoader] config.json not found');
      } catch (e) {
        Logs().v('[ConfigLoader] config.json not found', e);
      }
    }

    return store;
  }
}

extension AppSettingsBoolExtension on AppSettings<bool> {
  bool get value {
    final value = Result(() => AppSettings.store.getBool(key));
    final error = value.asError;
    if (error != null) {
      Logs().e(
        'Unable to fetch $key from storage. Removing entry...',
        error.error,
        error.stackTrace,
      );
    }
    return value.asValue?.value ?? defaultValue;
  }

  Future<void> setItem(bool value) => AppSettings.store.setBool(key, value);
}

extension AppSettingsStringExtension on AppSettings<String> {
  String get value {
    final value = Result(() => AppSettings.store.getString(key));
    final error = value.asError;
    if (error != null) {
      Logs().e(
        'Unable to fetch $key from storage. Removing entry...',
        error.error,
        error.stackTrace,
      );
    }
    return value.asValue?.value ?? defaultValue;
  }

  Future<void> setItem(String value) => AppSettings.store.setString(key, value);
}

extension AppSettingsIntExtension on AppSettings<int> {
  int get value {
    final value = Result(() => AppSettings.store.getInt(key));
    final error = value.asError;
    if (error != null) {
      Logs().e(
        'Unable to fetch $key from storage. Removing entry...',
        error.error,
        error.stackTrace,
      );
    }
    return value.asValue?.value ?? defaultValue;
  }

  Future<void> setItem(int value) => AppSettings.store.setInt(key, value);
}

extension AppSettingsDoubleExtension on AppSettings<double> {
  double get value {
    final value = Result(() => AppSettings.store.getDouble(key));
    final error = value.asError;
    if (error != null) {
      Logs().e(
        'Unable to fetch $key from storage. Removing entry...',
        error.error,
        error.stackTrace,
      );
    }
    return value.asValue?.value ?? defaultValue;
  }

  Future<void> setItem(double value) => AppSettings.store.setDouble(key, value);
}
