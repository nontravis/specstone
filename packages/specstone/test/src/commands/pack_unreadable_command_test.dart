@Tags(['integration'])
library;

import 'dart:io';

import 'package:test/test.dart';

import '../../../../specstone_core/test/helpers/git_repo.dart' show hasGit;
import '../../../../specstone_core/test/helpers/legacy_fixture.dart'
    show gitFixture;
import '../../../../specstone_core/test/helpers/posix_modes.dart';
import '../../../../specstone_core/test/helpers/shipped_pins.dart';
import '../../../../specstone_core/test/helpers/temp_tree.dart';
import '../../../../specstone_core/test/helpers/write_fixture.dart'
    show testHome;
import '../../helpers/write_runner.dart';

/// Writes the personal pack `locked` to the test home with no read permission.
void _lockedPack() {
  final file = File('${testHome().path}/.specstone/packs/locked/pack.yaml')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('name: locked\nversion: 1.0.0\n');
  expect(Process.runSync('chmod', ['000', file.path]).exitCode, 0);
  addTearDown(() => Process.runSync('chmod', ['644', file.path]));
}

void main() {
  final skip = unreadablePathSkipReason();

  test(
    'init --pack of an unreadable personal pack refuses pack_unreadable with '
    'exit 78 and writes nothing',
    () async {
      final root = await writeTree({'keep.txt': 'x\n'});
      _lockedPack();
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--pack', 'locked']), 78);

      expect(out.toString(), isEmpty);
      expect(
        err.toString(),
        startsWith('~/.specstone/packs/locked/pack.yaml: '),
      );
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
    },
    skip: skip,
  );

  test('migrate --add of an unreadable personal pack refuses pack_unreadable '
      'with exit 78', () async {
    final root = await gitFixture({
      '.specstone/config.yaml': shippedPinsConfig(),
    });
    final config = File('${root.path}/.specstone/config.yaml');
    final before = config.readAsStringSync();
    _lockedPack();
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--json', '--add', 'locked']), 78);

    expect(config.readAsStringSync(), before);

    expect(err.toString(), contains('"code": "pack_unreadable"'));
    expect(err.toString(), contains('~/.specstone/packs/locked/pack.yaml'));
  }, skip: hasGit ? skip : 'git is not available');
}
