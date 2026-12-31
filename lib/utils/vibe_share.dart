// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:vibe/config/app_config.dart';
import 'package:vibe/l10n/l10n.dart';
import 'package:vibe/utils/platform_infos.dart';
import 'package:vibe/widgets/matrix.dart';

/// Sharing words and links with other apps.
abstract class VibeShare {
  /// On a phone its share sheet opens; elsewhere, or with [copyOnly], the
  /// text is copied. Android itself says when something was copied.
  static Future<void> share(
    String text,
    BuildContext context, {
    bool copyOnly = false,
  }) async {
    final mobile = PlatformInfos.isMobile;
    if (mobile && !copyOnly) {
      final from = context.findRenderObject();
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          // where the sheet points to on a tablet
          sharePositionOrigin: from is RenderBox
              ? from.localToGlobal(Offset.zero) & from.size
              : null,
        ),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final copied = L10n.of(context).copiedToClipboard;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mobile) {
      messenger.showSnackBar(
        SnackBar(showCloseIcon: true, content: Text(copied)),
      );
    }
  }

  /// An invitation to chat with you.
  static Future<void> shareInviteLink(BuildContext context) async {
    final client = Matrix.of(context).client;
    final words = L10n.of(context);
    final me = client.userID!;
    final name = (await client.fetchOwnProfile()).displayName ?? me;
    if (!context.mounted) return;
    await share(words.inviteText(name, AppConfig.shareLink(me)), context);
  }
}
