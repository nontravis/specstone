import 'dart:io';

import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/path_pattern.dart';
import 'package:specstone_core/src/rendering/formatter.dart' show headerKey;
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';
import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';

/// The doc types the packs a `--remove` run removes define, as far as those
/// packs load.
final class RemovedDocTypes {
  const new({this.ids = const {}, this.paths = const []});

  /// The id of each doc type a removed pack defines.
  final Set<String> ids;

  /// The `path` pattern of each of those doc types that writes one.
  final List<PathPattern> paths;

  /// Whether a path pattern of a removed pack's doc type matches [docPath].
  bool typesPath(String docPath) =>
      paths.any((pattern) => pattern.matches(docPath));
}

/// Returns the doc types [removedPacks] define, each pack loaded beside
/// [keptPins] at its available version, with no project layer.
///
/// All removed packs load together first; when that fails, each loads alone
/// beside [keptPins]. A removed pack that does not load then, its folder gone
/// or a file unreadable, adds nothing: the caller falls back to the doc types
/// and checked folders of the kept pins, so the pack can still be removed.
RemovedDocTypes removedDocTypesOf(
  TemplateResolver templates, {
  required List<String> keptPins,
  required List<String> removedPacks,
  required Directory? homeDirectory,
}) {
  RemovedDocTypes? definedBy(List<String> packs) {
    try {
      final types = [
        for (final type
            in templates
                .resolveCarried(
                  packNames: [...keptPins, ...packs],
                  homeDirectory: homeDirectory,
                )
                .docTypes)
          if (packs.contains(type.pack)) type,
      ];
      return RemovedDocTypes(
        ids: {for (final type in types) type.id},
        paths: [
          for (final type in types)
            if (type.path case final path?) PathPattern(path),
        ],
      );
    } on TemplateFault {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  if (definedBy(removedPacks) case final all?) return all;
  final each = [
    for (final pack in removedPacks) ?definedBy([pack]),
  ];
  return RemovedDocTypes(
    ids: {for (final types in each) ...types.ids},
    paths: [for (final types in each) ...types.paths],
  );
}

/// Returns the refusal entry of the doc at [docPath] when the set a
/// `--remove` run leaves does not declare it, else null.
///
/// [lf] is its LF text, null when its bytes do not read; [match] is its doc
/// type in that set. The entry is the DocPath and, in parentheses,
/// `unreadable`, `doc types <ids> match` for two or more doc types,
/// `no doc type`, or, in file order, each frontmatter key as `field <key>`
/// and each `##` header as `section <header>` its doc type does not declare.
String? undeclaredEntryOf(String docPath, String? lf, DocTypeMatch match) {
  if (lf == null) return '$docPath (unreadable)';
  final what = switch (match) {
    MatchedDocType(:final docType) => _undeclaredKeysOf(lf, docType),
    AmbiguousDocType(:final docTypeIds) => [
      'doc types ${docTypeIds.join(', ')} match',
    ],
    NoDocType() => ['no doc type'],
  };
  return what.isEmpty ? null : '$docPath (${what.join(', ')})';
}

/// Returns, in file order and once each, the frontmatter keys and `##`
/// headers of [lf] that [docType] does not declare.
List<String> _undeclaredKeysOf(String lf, MergedDocType docType) {
  final doc = Doc.parse(lf);
  final fieldIds = {for (final field in docType.fields) field.id};
  final headers = {
    for (final section in docType.sections) headerKey(section.header),
  };
  return {
    for (final block in doc.frontmatter ?? const <KeyBlock>[])
      if (block.key.isNotEmpty && !fieldIds.contains(block.name))
        'field ${block.name}',
    for (final section in doc.sections)
      if (!headers.contains(headerKey(section.headerText)))
        'section ${section.headerText.trim()}',
  }.toList();
}

/// Throws [MigrateUsageError] naming each of [entries], the docs the packs left
/// after removing [removedPacks] do not declare, when there is one.
void refuseUndeclaredDocs(List<String> removedPacks, List<String> entries) {
  if (entries.isEmpty) return;
  throw MigrateUsageError(
    'the packs left after removing ${removedPacks.join(', ')} do not '
    'declare: ${entries.join(', ')}; run specstone delete on each doc, or '
    'remove the named section or field, first',
  );
}
