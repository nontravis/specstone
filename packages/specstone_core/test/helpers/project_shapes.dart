import 'dart:io';

import 'check_fixture.dart';
import 'grouped_fixture.dart';
import 'nested_fixture.dart';
import 'shipped_pins.dart';
import 'target_fixture.dart';
import 'write_fixture.dart';

const _configPath = '.specstone/config.yaml';

/// One project shape the CLI supports: its docs and its `config.yaml` text.
final class ProjectShape {
  const new({required this.name, required this.files, required this.config});

  /// The test label.
  final String name;

  /// Every file but the config, keyed by path from the project root.
  final Map<String, String> files;

  /// The text of `.specstone/config.yaml`.
  final String config;

  /// Every file of the shape, the config included.
  Map<String, String> get allFiles => {...files, _configPath: config};
}

/// The name of every shape of the catalog, in catalog order: the baseline tree,
/// which `writeBaselineTree` writes, is not one.
// D8: one catalog of project shapes for the shape-by-command matrix.
const List<String> projectShapeNames = [
  'flat',
  'nested',
  'grouped',
  'feature_grouped',
  'two_targets',
  'plugin_era',
  'floor_pins',
];

/// Returns every shape of the catalog, in [projectShapeNames] order.
///
/// Call it inside a test, as [projectShape].
Future<List<ProjectShape>> projectShapes() async => [
  for (final name in projectShapeNames) await projectShape(name),
];

/// Returns the catalog shape named [name], one of [projectShapeNames].
///
/// Call it inside a test: the two-target shape is written to a temp tree and
/// read back, so its files stay the ones `writeTwinProject` writes.
Future<ProjectShape> projectShape(String name) async => switch (name) {
  'flat' => _shapeOf(name, _flatFiles()),
  'nested' => _shapeOf(
    name,
    withApprovalHashes(
      withCodeFingerprints({
        ...checkProjectFiles(),
        ...nestedFiles(),
        ...nestedRecords(),
      }),
    ),
  ),
  'grouped' => _shapeOf(name, groupedFiles()),
  'feature_grouped' => _shapeOf(name, featureGroupedFiles()),
  'two_targets' => _shapeOf(name, _readTree(await writeTwinProject())),
  'plugin_era' => ProjectShape(
    name: name,
    files: _withoutConfig(_flatFiles()),
    config:
        '${shippedPinsConfig(shippedPinsDefaultPacks, const [])}'
        'agent_files_version: 1.0.0\n',
  ),
  'floor_pins' => ProjectShape(
    name: name,
    files: _withoutConfig(_flatFiles()),
    config: shippedPinsAtFloor(),
  ),
  _ => throw ArgumentError.value(name, 'name', 'is no catalog shape'),
};

// The shared fixture's persona holds a `## Profile` section the persona type
// does not declare, so `format` refuses it; the catalog declares `Snapshot`.
Map<String, String> _flatFiles() => {
  ...writeProject,
  'docs/prds/personas/buyer/PERSONA.md':
      '---\ndraft: true\nreference:\n  - login/email_login\n---\n\n'
      '# Buyer\n\n## Snapshot\nBuys things.\n',
};

ProjectShape _shapeOf(String name, Map<String, String> all) => ProjectShape(
  name: name,
  files: _withoutConfig(all),
  config: all[_configPath]!,
);

Map<String, String> _withoutConfig(Map<String, String> all) => {
  for (final MapEntry(:key, :value) in all.entries)
    if (key != _configPath) key: value,
};

Map<String, String> _readTree(Directory root) {
  final prefix = '${root.path}${Platform.pathSeparator}';
  return {
    for (final entity in root.listSync(recursive: true, followLinks: false))
      if (entity is File)
        entity.path
            .substring(prefix.length)
            .replaceAll(Platform.pathSeparator, '/'): entity
            .readAsStringSync(),
  };
}
