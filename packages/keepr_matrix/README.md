# keepr_matrix

The Rust Matrix library (`matrix-sdk-ffi`) for Keepr, with Dart bindings made
by UniFFI. Only `lib/core/` in the app uses it. The plan is in
`docs/keepr-rust.md`.

- `tool/versions.env`: the versions it's built from, and the parts switched on
- `tool/fetch.sh`: gets the library and the generator, and applies our patch
- `tool/uniffi-dart.patch`: our fixes to the generator
  1. Rust may call back from any thread (without this the app would crash)
  2. names with "Error" in the middle match everywhere
  3. enums and durations in callbacks are read correctly
- `tool/trial.dart`: two accounts talk through a local server
- `lib/` is made by the generator (the "Rust core" workflow checks that it
  still matches; when it doesn't, that run prints the new files)
- `native/` isn't kept here: `.github/actions/matrix-library` builds the
  phone's library or takes it from the cache
