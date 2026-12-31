// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:matrix/matrix.dart';

/// Your chat wallpaper, kept with the account so your other devices have it.
class ApplicationAccountConfig {
  final Uri? wallpaperUrl;
  final double? wallpaperOpacity;
  final double? wallpaperBlur;

  const ApplicationAccountConfig({
    this.wallpaperUrl,
    this.wallpaperOpacity,
    this.wallpaperBlur,
  });

  factory ApplicationAccountConfig.fromJson(Map<String, dynamic> json) {
    final url = json['wallpaper_url'];
    final opacity = json['wallpaper_opacity'];
    final blur = json['wallpaper_blur'];
    return ApplicationAccountConfig(
      wallpaperUrl: url is String ? Uri.tryParse(url) : null,
      // anything odd shows the photo as it is
      wallpaperOpacity: opacity is num && opacity >= 0 && opacity <= 1
          ? opacity.toDouble()
          : 1,
      wallpaperBlur: blur is num ? blur.toDouble() : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'wallpaper_url': wallpaperUrl?.toString(),
    'wallpaper_opacity': wallpaperOpacity,
    'wallpaper_blur': wallpaperBlur,
  };
}

extension ApplicationAccountConfigExtension on Client {
  /// An old name: a new one would lose the wallpaper people have.
  static const String accountDataKey = 'im.fluffychat.account_config';

  ApplicationAccountConfig get applicationAccountConfig =>
      ApplicationAccountConfig.fromJson({
        ...?accountData[accountDataKey]?.content,
      });

  Future<void> setApplicationAccountConfig(ApplicationAccountConfig config) =>
      setAccountData(userID!, accountDataKey, config.toJson());

  /// Changes only what [config] says; the rest stays.
  Future<void> updateApplicationAccountConfig(ApplicationAccountConfig config) {
    final now = applicationAccountConfig;
    return setApplicationAccountConfig(
      ApplicationAccountConfig(
        wallpaperUrl: config.wallpaperUrl ?? now.wallpaperUrl,
        wallpaperOpacity: config.wallpaperOpacity ?? now.wallpaperOpacity,
        wallpaperBlur: config.wallpaperBlur ?? now.wallpaperBlur,
      ),
    );
  }
}
