// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:vibe/widgets/app_lock.dart';
import 'package:vibe/widgets/future_loading_dialog.dart';

/// Picks files with the phone's own picker; none when it was closed. Keepr's
/// lock waits meanwhile, or it would lock behind the picker.
Future<List<XFile>> selectFiles(
  BuildContext context, {
  String? title,
  FileType type = FileType.any,
  bool allowMultiple = false,
}) async {
  Future<List<XFile>> pick() async {
    if (!allowMultiple) {
      final one = await FilePicker.pickFile(type: type, dialogTitle: title);
      return [?one?.xFile];
    }
    final some = await FilePicker.pickFiles(type: type, dialogTitle: title);
    return some?.xFiles ?? const [];
  }

  final picked = await AppLock.of(
    context,
  ).pauseWhile(showFutureLoadingDialog(context: context, future: pick));
  return picked.result ?? const [];
}
