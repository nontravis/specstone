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

## Packs

A pack is a folder of YAML. `pack.yaml` names the pack, its version, and the pack it `extends`; each other file
defines one doc type, and `patterns/` holds ready-made sets of items. The shipped packs under
[`packages/specstone_core/packs/`](packages/specstone_core/packs/) are the reference.

### Improve a shipped pack

Send fixes to a doc type and new patterns as pull requests:

1. Edit the pack under `packages/specstone_core/packs/<pack>/` and raise `version` in its `pack.yaml`.
2. Regenerate the shipped copy: run `dart run tool/generate_shipped_packs.dart` in `packages/specstone_core/`.
3. Run the pack's tests in `packages/specstone_core/test/packs/<pack>/`, then the package's full `dart test`.
4. Run `specstone migrate` in every `examples/*/project/` (see [Examples](#examples)).

### Start a new pack

A new pack starts outside this repository, as a personal pack:

1. Create `~/.specstone/packs/<name>/` with a `pack.yaml` that extends `prd-core` or another shipped pack, and add
   its doc types.
2. Pin it in a real project with `specstone migrate --add <name>`, and write docs with it until `specstone check`
   stays clean.
3. Share it from your own repository; anyone can copy it into their `~/.specstone/packs/`.

To have it ship with Specstone, open an issue that links the pack and a project using it. A shipped pack also needs
tests under `packages/specstone_core/test/packs/<name>/` and, where it fits, an example project under `examples/`.

## Examples

A change that bumps a pack version runs `specstone migrate` in every `examples/*/project/` folder in the same change.
Check them all with a CLI built from your checkout (the script needs `jq`):

```sh
tool/check_examples.sh <path to the specstone binary>
```
