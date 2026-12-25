// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

// Hands over the library built beforehand (building it takes too long to do
// on every app build). The workflows put it in native/.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    final folder = '${code.targetOS.name}-${code.targetArchitecture.name}';
    final file = input.packageRoot.resolve(
      'native/$folder/${code.targetOS.dylibFileName('matrix_sdk_ffi')}',
    );
    if (!File.fromUri(file).existsSync()) {
      // phones must have it; code checks and other devices do without
      if (folder != 'android-arm64') return;
      throw StateError(
        'The Matrix library is missing: ${file.toFilePath()}. The action '
        '.github/actions/matrix-library builds it.',
      );
    }
    output.dependencies.add(file);
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'uniffi:matrix_sdk_ffi',
        linkMode: DynamicLoadingBundled(),
        file: file,
      ),
    );
  });
}
