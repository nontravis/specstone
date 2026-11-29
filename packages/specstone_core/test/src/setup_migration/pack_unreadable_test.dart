@Tags(['integration'])
library;

import 'dart:io';

import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/posix_modes.dart';
import '../../helpers/temp_tree.dart';

/// Writes the personal pack `locked` to a home, sets [mode] on [at] (a path
/// under the pack folder, or the folder itself when empty), and loads it as a
/// listed pin.
Future<Object?> _loadWith(String mode, {String at = ''}) async {
  final home = await writeTree({
    '.specstone/packs/locked/pack.yaml': 'name: locked\nversion: 1.0.0\n',
    '.specstone/packs/locked/ghost.yaml':
        'id: ghost\nsections:\n  - {id: body, header: Body}\n',
  });
  final folder = '${home.path}/.specstone/packs/locked';
  final target = at.isEmpty ? folder : '$folder/$at';
  expect(Process.runSync('chmod', [mode, target]).exitCode, 0);
  final restored = at.isEmpty ? '755' : '644';
  addTearDown(() => Process.runSync('chmod', [restored, target]));
  try {
    TemplateResolver().resolveCarried(
      packNames: ['prd-core', 'locked'],
      homeDirectory: home,
    );
  } on Object catch (error) {
    return error;
  }
  return null;
}

Matcher _unreadable(String file) => isA<TemplateFault>()
    .having((fault) => fault.code, 'code', FaultCode.packUnreadable)
    .having((fault) => fault.exitStatus, 'exitStatus', 78)
    .having((fault) => fault.file, 'file', file);

void main() {
  final skip = unreadablePathSkipReason();

  test(
    'a listed personal pin whose pack.yaml cannot be read is pack_unreadable '
    'naming the file',
    () async {
      expect(
        await _loadWith('000', at: 'pack.yaml'),
        _unreadable('~/.specstone/packs/locked/pack.yaml'),
      );
    },
    skip: skip,
  );

  test('a pack folder with no search permission is pack_unreadable naming its '
      'pack.yaml, not a missing key', () async {
    expect(
      await _loadWith('000'),
      _unreadable('~/.specstone/packs/locked/pack.yaml'),
    );
  }, skip: skip);

  test(
    'a pack folder that cannot be listed is pack_unreadable naming the folder',
    () async {
      expect(await _loadWith('100'), _unreadable('~/.specstone/packs/locked'));
    },
    skip: skip,
  );

  test(
    'a doc-type file of a pack that cannot be read is pack_unreadable naming '
    'the file',
    () async {
      expect(
        await _loadWith('000', at: 'ghost.yaml'),
        _unreadable('~/.specstone/packs/locked/ghost.yaml'),
      );
    },
    skip: skip,
  );
}
