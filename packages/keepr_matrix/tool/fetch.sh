#!/usr/bin/env bash
# Fetches the Matrix library and the patched Dart generator into $1.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$1"
. "$here/versions.env"
mkdir -p "$work"
git clone -q --depth 1 --branch "$SDK_TAG" https://github.com/matrix-org/matrix-rust-sdk "$work/sdk"
git init -q "$work/uniffi-dart"
cd "$work/uniffi-dart"
git fetch -q --depth 200 https://github.com/Uniffi-Dart/uniffi-dart "$UNIFFI_DART_REF"
git checkout -q "$UNIFFI_DART"
git apply "$here/uniffi-dart.patch"

# The room list never gets the words of a message that opens only once.
git -C "$work/sdk" apply "$here/sdk-room-list.patch"

# The search index is switched on there for everyone; leave it out.
sed -i '/^matrix-sdk = {/,/^\]/{/"experimental-search"/d;s/"federation-api",/"federation-api"/}' \
  "$work/sdk/bindings/matrix-sdk-ffi/Cargo.toml"
