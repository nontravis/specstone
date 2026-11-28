import 'dart:io';

import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/pack_version.dart';
import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';

/// One pack `--pack` takes.
final class PackListEntry {
  const new({
    required this.name,
    required this.version,
    required this.isPersonal,
  });

  /// The pack's name.
  final String name;

  /// The version this Specstone or the home folder carries.
  final PackVersion version;

  /// Whether the pack comes from `~/.specstone/packs/`, not the binary.
  final bool isPersonal;

  /// Returns the entry as the `--json` list gives it.
  Map<String, Object> toJson() => {
    'name': name,
    'version': version.toString(),
    'personal': isPersonal,
  };
}

/// The packs `--pack` takes, with the warnings the listing raised.
final class PackList {
  const new({required this.packs, required this.warnings});

  /// Each pack, by name in code point order.
  final List<PackListEntry> packs;

  /// One message per home-folder pack that did not load.
  final List<String> warnings;
}

/// Lists each shipped pack and each home-folder pack `--pack` takes.
///
/// A home-folder folder that shares a shipped pack's name lists once, as
/// shipped, as the loader reads the shipped pack first. A home-folder pack
/// whose manifest does not load or cannot be read has no entry and one warning
/// naming its folder.
PackList listPacks(
  TemplateResolver templates, {
  required Directory? homeDirectory,
}) {
  final shippedNames = templates.shippedPackNames();
  final shipped = templates.availableManifests(
    shippedNames,
    homeDirectory: homeDirectory,
  );
  final entries = [
    for (final MapEntry(:key, :value) in shipped.entries)
      PackListEntry(name: key, version: value.version, isPersonal: false),
  ];
  final warnings = <String>[];
  for (final name in templates.personalPackFolders(homeDirectory)) {
    if (shippedNames.contains(name)) continue;
    try {
      final manifest = templates.availableManifests([
        name,
      ], homeDirectory: homeDirectory)[name]!;
      entries.add(
        PackListEntry(name: name, version: manifest.version, isPersonal: true),
      );
    } on TemplateFault catch (fault) {
      warnings.add('~/.specstone/packs/$name/: ${fault.message}');
    } on FileSystemException catch (error) {
      warnings.add(
        '~/.specstone/packs/$name/: '
        '${error.osError?.message ?? error.message}',
      );
    }
  }
  entries.sort((a, b) => compareCodePoints(a.name, b.name));
  return PackList(packs: entries, warnings: warnings);
}
