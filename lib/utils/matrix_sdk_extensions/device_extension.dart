// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:vibe/vibe/keepr_icons.dart';
import 'package:flutter/material.dart';

import 'package:matrix/matrix.dart';

IconData _getIconFromName(String displayname) {
  final name = displayname.toLowerCase();
  if ({'android'}.any(name.contains)) {
    return KeeprIcons.phone_android;
  }
  if ({'ios', 'ipad', 'iphone', 'ipod'}.any(name.contains)) {
    return KeeprIcons.phone_iphone;
  }
  if ({
    'web',
    'http://',
    'https://',
    'firefox',
    'chrome',
    '/_matrix',
    'safari',
    'opera',
  }.any(name.contains)) {
    return KeeprIcons.web;
  }
  if ({'desktop', 'windows', 'macos', 'linux', 'ubuntu'}.any(name.contains)) {
    return KeeprIcons.desktop_mac;
  }
  return KeeprIcons.device_unknown;
}

extension DeviceExtension on Device {
  String get displayname =>
      (displayName?.isNotEmpty ?? false) ? displayName! : 'Unknown device';

  IconData get icon => _getIconFromName(displayname);
}

extension DeviceKeysExtension on DeviceKeys {
  String get displayname => (deviceDisplayName?.isNotEmpty ?? false)
      ? deviceDisplayName!
      : 'Unknown device';

  IconData get icon => _getIconFromName(displayname);
}
