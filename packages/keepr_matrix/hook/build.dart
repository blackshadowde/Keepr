// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

// Hands over the library built beforehand (building it takes too long to do
// on every app build).
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    final folder = '${code.targetOS.name}-${code.targetArchitecture.name}';
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'uniffi:matrix_sdk_ffi',
        linkMode: DynamicLoadingBundled(),
        file: input.packageRoot.resolve(
          'native/$folder/${code.targetOS.dylibFileName('matrix_sdk_ffi')}',
        ),
      ),
    );
  });
}
