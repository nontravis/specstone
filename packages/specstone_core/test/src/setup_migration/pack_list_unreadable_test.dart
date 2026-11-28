@Tags(['integration'])
library;

import 'dart:io';

import 'package:specstone_core/src/setup_migration/pack_list.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/posix_modes.dart';
import '../../helpers/temp_tree.dart';

void main() {
  test('a home-folder pack.yaml that cannot be read has no entry and one '
      'warning names it, and the other packs list', () async {
    final home = await writeTree({
      '.specstone/packs/locked/pack.yaml': 'name: locked\nversion: 1.0.0\n',
      '.specstone/packs/acme/pack.yaml': 'name: acme\nversion: 1.2.0\n',
    });
    final locked = File('${home.path}/.specstone/packs/locked/pack.yaml');
    expect(Process.runSync('chmod', ['000', locked.path]).exitCode, 0);
    addTearDown(() => Process.runSync('chmod', ['644', locked.path]));

    final list = listPacks(TemplateResolver(), homeDirectory: home);

    expect(list.packs.map((pack) => pack.name), contains('acme'));
    expect(list.packs.map((pack) => pack.name), isNot(contains('locked')));
    expect(list.warnings, hasLength(1));
    expect(list.warnings.single, contains('locked'));
  }, skip: unreadablePathSkipReason());
}
