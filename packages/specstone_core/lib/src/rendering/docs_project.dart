import 'dart:io';

import 'package:specstone_core/src/canonical_path.dart';
import 'package:specstone_core/src/doc_model/doc_link.dart' show docsFolderName;
import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/records_root.dart';
import 'package:specstone_core/src/document_writing/journal_bounds.dart'
    show requireWritableTarget;
import 'package:specstone_core/src/document_writing/root_trust.dart';
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:specstone_core/src/templates/check_settings.dart';
import 'package:specstone_core/src/templates/cleanup_bounds.dart';
import 'package:specstone_core/src/templates/code_target.dart';
import 'package:specstone_core/src/templates/merged_set.dart';
import 'package:specstone_core/src/templates/models/matrix_mode.dart';
import 'package:specstone_core/src/templates/project_config.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';

final String _separator = Platform.pathSeparator;

/// The file or folder a `format` or `build` run works on.
///
/// Its [entity] is canonical, so it compares against the docs root without
/// symbolic links in the way.
final class Target {
  new(this.entity, this.docPath);

  /// The existing file or folder, at its canonical path.
  final FileSystemEntity entity;

  /// The path relative to the docs root, `/`-separated; `''` for the root.
  final String docPath;

  /// Whether the target is the docs root itself.
  bool get isDocsRoot => docPath.isEmpty;
}

/// A Specstone project opened for rendering: its root, docs root, and the
/// doc types its path patterns come from.
///
/// Every path it holds or compares is canonical, because a working directory
/// may sit behind a symbolic link (macOS temp folders do) and "inside the
/// docs root" must hold through it.
final class DocsProject {
  new _({
    required this.trust,
    required this.targets,
    required Map<CodeTarget, Directory> codeRoots,
    required Map<CodeTarget, List<String>> nestedRoots,
    required this.matrixMode,
    required this.numberLabelPrefixes,
    required this.cleanup,
    required this.check,
    required this.matcher,
    required this.set,
  }) : _codeRoots = codeRoots,
       _nestedRoots = nestedRoots;

  /// Opens the project holding [workingDirectory] and loads its doc types.
  ///
  /// Throws `project_not_found` before any pack is read when no folder from
  /// [workingDirectory] upward holds `.specstone/config.yaml`; a
  /// `TemplateFault` from [templates] propagates unchanged.
  static DocsProject open({
    required TemplateResolver templates,
    required Directory workingDirectory,
    required Directory? homeDirectory,
  }) {
    final trust = RootTrust.locate(
      workingDirectory,
      homeDirectory: homeDirectory,
    );
    final set = templates.resolve(
      workingDirectory: workingDirectory,
      homeDirectory: homeDirectory,
    );
    return DocsProject._of(trust, set);
  }

  /// Opens the project holding [workingDirectory] on [set], the merged doc
  /// types the caller already holds.
  ///
  /// No pack is resolved and no pin is checked against its carried version, so
  /// a caller can read a project at the version a run moves it to. Throws
  /// `project_not_found` as [open] does.
  static DocsProject onSet(
    MergedSet set, {
    required Directory workingDirectory,
    required Directory? homeDirectory,
  }) => DocsProject._of(
    RootTrust.locate(workingDirectory, homeDirectory: homeDirectory),
    set,
  );

  static DocsProject _of(RootTrust trust, MergedSet set) {
    final projectRoot = trust.projectRoot;
    final config = ProjectConfig.read(projectRoot);
    final targets = List<CodeTarget>.unmodifiable(config.targets);
    final codeRoots = Map<CodeTarget, Directory>.unmodifiable({
      for (final target in targets)
        target: codeRootFolderOf(projectRoot, target),
    });
    return DocsProject._(
      trust: trust,
      targets: targets,
      codeRoots: codeRoots,
      nestedRoots: Map<CodeTarget, List<String>>.unmodifiable(
        nestedRootsByTarget(codeRoots),
      ),
      matrixMode: config.matrixMode,
      numberLabelPrefixes: config.numberLabelPrefixes,
      cleanup: config.cleanup,
      check: config.check,
      matcher: DocTypeMatcher(set, targetNames: config.targetNames),
      set: set,
    );
  }

  /// The Verification matrix mode the config names; read once at open.
  final MatrixMode matrixMode;

  /// The project's own number label prefixes, each as written; read once at
  /// open.
  final List<String> numberLabelPrefixes;

  /// The bounds that keep the saved bundles and reports small; read once at
  /// open.
  final CleanupBounds cleanup;

  /// The settings of `check:`; read once at open.
  final CheckSettings check;

  /// The roots and whether this machine's Owner trusts them for writes.
  final RootTrust trust;

  /// The canonical project root.
  Directory get projectRoot => trust.projectRoot;

  /// The canonical `<project root>/docs/`, which may not exist.
  Directory get docsRoot => trust.docsRoot;

  /// The `.specstone/records/` folder as a walk target, or null when it is
  /// absent or a symbolic link.
  Target? get recordsTarget {
    final folder = recordsRootOf(projectRoot);
    return folder == null ? null : Target(folder, recordsFolderDocPath);
  }

  /// The config's code targets, in config order.
  final List<CodeTarget> targets;

  /// The named targets, in config order; empty with one unnamed target.
  List<String> get targetNames => targetNamesOf(targets);

  final Map<CodeTarget, Directory> _codeRoots;
  final Map<CodeTarget, List<String>> _nestedRoots;

  /// Returns [target]'s code root as [codeRootFolderOf] read it at open.
  ///
  /// Throws an [ArgumentError] for a target the config does not name.
  Directory codeRootOf(CodeTarget target) =>
      _codeRoots[target] ?? (throw _unknownTarget(target));

  /// Returns the code roots of the other targets that lie inside [target]'s,
  /// as [nestedRootsOf] reads them at open.
  List<String> nestedRootsOf(CodeTarget target) =>
      _nestedRoots[target] ?? (throw _unknownTarget(target));

  ArgumentError _unknownTarget(CodeTarget target) =>
      ArgumentError.value(target, 'target', 'is not a target of the project');

  /// Throws `output_not_writable` unless the Owner trusts the roots and a
  /// write to [path] lands inside the project or docs root and below no `.git`
  /// entry, as the disk stands now.
  ///
  /// The gate of every write outside the journal; see [requireWritableTarget].
  void requireWritablePath(String path) => requireWritableTarget(
    path,
    projectRoot: projectRoot,
    docsRoot: docsRoot,
    trust: trust,
  );

  /// Finds the doc type of a DocPath.
  final DocTypeMatcher matcher;

  /// The merged doc types [matcher] reads.
  final MergedSet set;

  /// Resolves [target] from [workingDirectory] to an existing file or folder
  /// inside the docs root, or, with [includeRecordsRoot], the records root.
  ///
  /// A path naming nothing from [workingDirectory] is read from the docs root,
  /// then from the project root, so `prds/...` and `.specstone/records/...`
  /// resolve as printed. A null [target] takes the docs root when
  /// [defaultsToDocsRoot] is set and is `target_missing` otherwise. Throws
  /// `target_not_found` for a path that does not exist and
  /// `target_outside_docs_root` for one whose canonical path lies in no root
  /// the call accepts.
  Target resolveTarget(
    String? target, {
    required Directory workingDirectory,
    required bool defaultsToDocsRoot,
    bool includeRecordsRoot = false,
  }) {
    if (target != null) {
      return _targetAt(
        _existingPathOf(target, workingDirectory),
        asGiven: target,
        includeRecordsRoot: includeRecordsRoot,
      );
    }
    if (!defaultsToDocsRoot) {
      throw RenderFault(
        RenderFaultCode.targetMissing,
        'no target given: name a file or folder under the docs root to build',
      );
    }
    return _targetAt(
      docsRoot.path,
      asGiven: 'docs/',
      includeRecordsRoot: includeRecordsRoot,
    );
  }

  /// Returns the DocPath of the file [path] names from [workingDirectory], or
  /// null when it names no existing file inside the docs root or the records
  /// root.
  ///
  /// Symbolic links and `..` resolve first, as [resolveTarget] resolves them.
  String? docPathAt(String path, {required Directory workingDirectory}) {
    final absolute = absoluteFrom(workingDirectory, path);
    if (!FileSystemEntity.isFileSync(absolute)) return null;
    return _docPathOf(File(absolute).resolveSymbolicLinksSync());
  }

  /// Returns [entity] relative to the project root with `/` separators, or
  /// its absolute path when it lies outside the project root.
  ///
  /// A path in the docs root prints as `docs/...` even when `docs` is a link
  /// to a folder outside the project. [entity] may not exist yet; its nearest
  /// existing ancestor is made canonical first.
  String displayPath(FileSystemEntity entity) {
    final path = canonicalPath(entity.absolute.path);
    final docPath = _docsDocPathOf(path);
    if (docPath != null) {
      return docPath.isEmpty ? docsFolderName : '$docsFolderName/$docPath';
    }
    final root = projectRoot.path;
    if (path == root) return '.';
    final prefix = root.endsWith(_separator) ? root : '$root$_separator';
    if (!path.startsWith(prefix)) return path;
    return path.substring(prefix.length).split(_separator).join('/');
  }

  /// Whether [entity] is the docs root or lies below it.
  ///
  /// [entity] may not exist yet. Symbolic links and `..` segments are resolved
  /// first, so no spelling of a path inside the docs root compares as outside.
  bool isInsideDocsRoot(FileSystemEntity entity) =>
      _docsDocPathOf(canonicalPath(entity.absolute.path)) != null;

  /// Returns the path [target] names from [workingDirectory] when something
  /// exists there, else under the docs root, else under the project root.
  ///
  /// With none of the three existing it returns the working-directory path, so
  /// the caller reports `target_not_found` for what the user typed.
  String _existingPathOf(String target, Directory workingDirectory) {
    final fromWorkingDirectory = absoluteFrom(workingDirectory, target);
    for (final candidate in [
      fromWorkingDirectory,
      absoluteFrom(docsRoot, target),
      absoluteFrom(projectRoot, target),
    ]) {
      if (FileSystemEntity.typeSync(candidate) !=
          FileSystemEntityType.notFound) {
        return candidate;
      }
    }
    return fromWorkingDirectory;
  }

  Target _targetAt(
    String path, {
    required String asGiven,
    required bool includeRecordsRoot,
  }) {
    final type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.notFound) {
      throw RenderFault(
        RenderFaultCode.targetNotFound,
        'the target $asGiven does not exist',
      );
    }
    final canonical = File(path).resolveSymbolicLinksSync();
    final docPath = includeRecordsRoot
        ? _docPathOf(canonical)
        : _docsDocPathOf(canonical);
    if (docPath == null) {
      throw RenderFault(
        RenderFaultCode.targetOutsideDocsRoot,
        'the target $asGiven lies outside the docs root docs/',
      );
    }
    final entity = type == FileSystemEntityType.directory
        ? Directory(canonical)
        : File(canonical);
    return Target(entity, docPath);
  }

  /// Returns [canonical] as a DocPath of the docs root or the records root,
  /// or null when in neither.
  String? _docPathOf(String canonical) =>
      docPathOfPath(canonical, docsRoot: docsRoot, projectRoot: projectRoot);

  /// Returns [canonical] relative to the docs root, or null when outside.
  String? _docsDocPathOf(String canonical) {
    final root = docsRoot.path;
    if (canonical == root) return '';
    final prefix = root.endsWith(_separator) ? root : '$root$_separator';
    if (!canonical.startsWith(prefix)) return null;
    return canonical.substring(prefix.length).split(_separator).join('/');
  }
}
