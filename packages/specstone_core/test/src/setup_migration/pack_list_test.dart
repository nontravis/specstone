import 'dart:io';

import 'package:specstone_core/src/setup_migration/pack_list.dart';
import 'package:specstone_core/src/templates/shipped_pack_files.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/temp_tree.dart';

PackList _list(Directory? home) =>
    listPacks(TemplateResolver(), homeDirectory: home);

String _manifest(String name, String version) =>
    'name: $name\nversion: $version\n';

void main() {
  test('lists every shipped pack by name with its carried version', () {
    final list = _list(null);

    final shipped = shippedPackVersions();
    expect([
      for (final pack in list.packs) pack.name,
    ], shipped.keys.toList()..sort());
    for (final pack in list.packs) {
      expect(pack.version.toString(), shipped[pack.name], reason: pack.name);
      expect(pack.isPersonal, isFalse, reason: pack.name);
    }
    expect(list.warnings, isEmpty);
  });

  test('a home-folder pack is listed as personal, in name order with the '
      'shipped packs', () async {
    final home = await writeTree({
      '.specstone/packs/acme/pack.yaml': _manifest('acme', '1.2.0'),
    });

    final list = _list(home);

    final names = [for (final pack in list.packs) pack.name];
    expect(names, [...names]..sort());
    final acme = list.packs.singleWhere((pack) => pack.name == 'acme');
    expect(acme.isPersonal, isTrue);
    expect(acme.version.toString(), '1.2.0');
    expect(acme.toJson(), {
      'name': 'acme',
      'version': '1.2.0',
      'personal': true,
    });
    expect(list.warnings, isEmpty);
  });

  test('a home-folder pack whose pack.yaml does not load has no entry and one '
      'warning names it', () async {
    final home = await writeTree({
      '.specstone/packs/broken/pack.yaml': _manifest('broken', '1.0'),
      '.specstone/packs/acme/pack.yaml': _manifest('acme', '1.2.0'),
    });

    final list = _list(home);

    expect(list.packs.map((pack) => pack.name), isNot(contains('broken')));
    expect(list.packs.map((pack) => pack.name), contains('acme'));
    expect(list.warnings, hasLength(1));
    expect(list.warnings.single, contains('broken'));
  });

  test('a home-folder folder named like a shipped pack lists once, as '
      'shipped', () async {
    final home = await writeTree({
      '.specstone/packs/marketing/pack.yaml': _manifest('marketing', '9.9'),
    });

    final list = _list(home);

    final marketing = list.packs.where((pack) => pack.name == 'marketing');
    expect(marketing, hasLength(1));
    expect(marketing.single.isPersonal, isFalse);
    expect(
      marketing.single.version.toString(),
      shippedPackVersions()['marketing'],
    );
    expect(list.warnings, isEmpty);
  });

  test('a home-folder folder whose name --pack refuses has no entry', () async {
    final home = await writeTree({
      '.specstone/packs/My_Pack/pack.yaml': _manifest('My_Pack', '1.0.0'),
    });

    final list = _list(home);

    expect(list.packs.map((pack) => pack.name), isNot(contains('My_Pack')));
    expect(list.warnings, isEmpty);
  });
}
