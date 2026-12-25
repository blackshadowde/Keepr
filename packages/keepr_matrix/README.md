# keepr_matrix

The Rust Matrix library (`matrix-sdk-ffi`) for Keepr, with Dart bindings made
by UniFFI. A trial: the app doesn't use it yet. The plan is in
`docs/keepr-rust.md`.

- `tool/versions.env`: the versions it's built from, and the parts switched on
- `tool/fetch.sh`: gets the library and the generator, and applies our patch
- `tool/uniffi-dart.patch`: our fixes to the generator
  1. Rust may call back from any thread (without this the app would crash)
  2. names with "Error" in the middle match everywhere
  3. enums and durations in callbacks are read correctly
- `tool/trial.dart`: two accounts talk through a local server
- `lib/` and `native/` are made by the "Rust core trial" workflow, which runs
  on every push to `keepr-rust` that touches this folder. Put `[size]` in the commit message to measure
  the phone library instead.
