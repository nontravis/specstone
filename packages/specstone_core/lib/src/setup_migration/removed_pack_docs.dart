import 'dart:io';

import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/path_pattern.dart';
import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/index_store.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/rendering/docs_project.dart';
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

/// Returns whether the set a `--remove` run leaves does not declare the doc.
///
/// [lf] is its LF text, null when its bytes do not read; [match] is its doc
/// type in that set. A doc is undeclared when it is unreadable, has no doc
/// type, matches two or more, or holds a frontmatter key or `##` header its
/// doc type does not declare.
bool isUndeclared(String? lf, DocTypeMatch match) {
  if (lf == null) return true;
  return switch (match) {
    MatchedDocType(:final docType) => _undeclaredKeysOf(lf, docType).isNotEmpty,
    AmbiguousDocType() || NoDocType() => true,
  };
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

/// Returns the address `specstone delete` resolves for each of [docPaths], the
/// docs a refused `--remove` run names, in their order.
///
/// The project opens at the pins its config holds, as every command opens it,
/// and is read once in memory: a doc it types prints `<doc type>:<name>` when
/// that names one doc. A doc it does not type, or every doc when the pins do
/// not open or the read fails with an `IndexFault`, prints its DocPath, which
/// resolves as a path under any set. [openStore] opens the index the read
/// fills.
List<String> deleteAddressesOf(
  List<String> docPaths, {
  required Directory root,
  required TemplateResolver templates,
  required Directory? homeDirectory,
  IndexStore Function() openStore = IndexStore.inMemory,
}) {
  final DocsProject project;
  try {
    project = DocsProject.open(
      templates: templates,
      workingDirectory: root,
      homeDirectory: homeDirectory,
    );
  } on TemplateFault {
    return docPaths;
  }
  final ReadSession session;
  try {
    session = ReadSession.readFrom(
      project,
      openStore(),
      workingDirectory: root,
    );
  } on IndexFault {
    return docPaths;
  }
  try {
    return [
      for (final docPath in docPaths)
        if (session.index.at(docPath) case final doc?)
          session.index.addressOf(doc)
        else
          docPath,
    ];
  } finally {
    session.close();
  }
}

/// Throws [MigrateUsageError] naming each of [addresses], the docs the packs
/// left after removing [removedPacks] cannot hold, as a delete command, when
/// there is one.
void refuseUndeclaredDocs(List<String> removedPacks, List<String> addresses) {
  if (addresses.isEmpty) return;
  final lines = [
    for (final address in addresses)
      runLine(specstoneCommand(['delete', address])),
  ];
  throw MigrateUsageError(
    'the packs left after removing ${removedPacks.join(', ')} cannot hold '
    'these docs; delete each, or remove the section or field only a removed '
    'pack declares, first\n${lines.join('\n')}',
  );
}
