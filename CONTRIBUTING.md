# Contributing

Specstone is a Dart pub workspace:

- `packages/specstone_core/`: the library: doc model, index and query, templates and packs, document writing,
  consistency check, setup and migration, and rendering.
- `packages/specstone/`: the `specstone` CLI executable.
- `examples/`: example projects; CI runs `tool/check_examples.sh` on each.

## Develop

From the repository root:

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
```

Run `dart test` inside each package directory, and run the CLI from source with:

```sh
dart run packages/specstone/bin/specstone.dart --version
```

## Examples

A change that bumps a pack version runs `specstone migrate` in every `examples/*/project/` folder in the same change.
Check them all with a CLI built from your checkout (the script needs `jq`):

```sh
tool/check_examples.sh <path to the specstone binary>
```
