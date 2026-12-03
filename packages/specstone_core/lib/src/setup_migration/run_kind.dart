import 'dart:io';

import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/records_root.dart'
    show fileOfDocPath;
import 'package:specstone_core/src/document_writing/move_journal.dart';
import 'package:specstone_core/src/release_version.dart';
import 'package:specstone_core/src/rendering/docs_project.dart';
import 'package:specstone_core/src/rendering/format_run.dart';
import 'package:specstone_core/src/setup_migration/agent_targets.dart';
import 'package:specstone_core/src/setup_migration/doc_file_text.dart';
import 'package:specstone_core/src/setup_migration/matrix_fold_pass.dart';
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart';
import 'package:specstone_core/src/setup_migration/tree_move.dart';
import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/code_target.dart' show twinNamesOf;
import 'package:specstone_core/src/templates/models/matrix_mode.dart';
import 'package:specstone_core/src/templates/project_config.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:specstone_core/src/version.dart';

/// What a `specstone migrate` run does at a project root.
enum RunKind {
  /// An unfinished migration journal is replayed.
  resume,

  /// At least one pin is older than its available pack version, or every pin
  /// is equal and a typed doc is off the layout `format` writes, an agent
  /// file or `specstone-*` skill or agent file drifts from what the CLI
  /// writes, an agent file group is missing from `agent_file_groups`, a
  /// per-target doc sits at a one-target path under two or more
  /// code targets, or a record holds a row the matrix fold pass folds.
  upgrade,

  /// Every pin equals its available pack version, every typed doc is laid
  /// out, no agent, skill, or agent-folder file drifts, no per-target doc
  /// needs the tree move, and no record holds a foldable row.
  none,
}

/// Chooses the run for the project at [root].
///
/// The caller refuses a shipped pin below its floor first, since that check
/// must also come before a document-writing journal's replay.
///
/// [RunKind.resume] when a migrate journal is pending; else the pins are
/// compared, in code point order, with the available pack versions: the first
/// newer pin throws `pack_pin_newer`. After the pin refusal and before any
/// [RunKind.upgrade] or [RunKind.none] result, an `agent_files_version` that
/// ranks above the running Version (`stampRankOf`; a dev stamp of the next
/// line ranks above only over an agent file that drifts) throws
/// `agent_files_newer`, whatever the older pins hold. Then any older pin gives
/// [RunKind.upgrade]. With every pin equal, a doc off its layout, generated
/// blocks aside, then any agent file drift (`agentFileDrifts`, the predicate
/// `check` uses, a malformed marker included), skill and agent file drift
/// (`skillAndAgentFileDrifts`), or an agent file group `agent_file_groups`
/// does not list (`unlistedGroupsOf`), then two or more code targets over a
/// per-target doc at a one-target path (`treeMovesOf`), then a row the matrix
/// fold pass folds, gives [RunKind.upgrade], otherwise [RunKind.none].
/// [homeDirectory] is the personal pack home, or null. With [hasPinChanges], a
/// run that would be [RunKind.none] or [RunKind.upgrade] is [RunKind.upgrade]
/// whatever the pins and files hold; the refusals above still apply. A pin
/// [removedPacks] names is never loaded or compared, so a pack whose folder
/// is gone or does not load can still be removed.
RunKind chooseRun(
  Directory root, {
  required TemplateResolver templates,
  required Directory? homeDirectory,
  bool hasPinChanges = false,
  List<String> removedPacks = const [],
}) {
  if (MoveJournal.pendingMigrate(root)) return RunKind.resume;
  final config = ProjectConfig.read(root);
  final pins = {
    for (final MapEntry(:key, :value) in config.pins.entries)
      if (!removedPacks.contains(key)) key: value,
  };
  final available = templates.availableManifests(
    pins.keys,
    homeDirectory: homeDirectory,
  );
  var older = false;
  for (final name in pins.keys.toList()..sort(compareCodePoints)) {
    final pin = pins[name]!;
    final carried = available[name]!.version;
    final compare = pin.compareTo(carried);
    if (compare > 0) throw pinNewerFault(name, pin, carried);
    if (compare < 0) older = true;
  }
  late final hasRefusalDrift = _hasCheckedDrift(
    root,
    templates,
    homeDirectory,
    pins.keys,
  );
  requireAgentFilesNotNewer(
    config.agentFilesVersion,
    runningVersion,
    hasFileDrift: () => hasRefusalDrift,
  );
  if (older || hasPinChanges) return RunKind.upgrade;
  if (_hasDocOffLayout(root, templates, homeDirectory)) return RunKind.upgrade;
  if (_hasAgentFileDrift(root, templates, homeDirectory)) {
    return RunKind.upgrade;
  }
  if (_hasTreeMove(root, templates, homeDirectory)) return RunKind.upgrade;
  return _hasFoldableRow(root, templates, homeDirectory)
      ? RunKind.upgrade
      : RunKind.none;
}

/// Whether the matrix fold pass has a row to fold in the docs as they lie,
/// the same decision the upgrade plan makes.
bool _hasFoldableRow(
  Directory root,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  final project = DocsProject.open(
    templates: templates,
    workingDirectory: root,
    homeDirectory: homeDirectory,
  );
  if (project.matrixMode == MatrixMode.edgeCase) return false;
  final docs = <MatrixFoldDoc>[];
  for (final docPath in docPathsOf(project.docsRoot, project.projectRoot)) {
    final match = project.matcher.match(docPath);
    final text = DocFileText.readFile(
      fileOfDocPath(
        docPath,
        docsRoot: project.docsRoot,
        projectRoot: project.projectRoot,
      ),
      docPath: docPath,
    );
    if (match is! MatchedDocType || text == null) continue;
    docs.add(
      MatrixFoldDoc(
        plannedPath: docPath,
        type: match.docType,
        target: match.target,
        lf: text.lf,
      ),
    );
  }
  return MatrixFoldPass.plan(project.matrixMode, project.set, docs) != null;
}

/// Throws `agent_files_newer` when [stamp] ranks [StampRank.above] [running].
///
/// A null [stamp] passes. [hasFileDrift] says whether an agent file differs
/// from what [running] writes; it is read only for the dev stamp of a pair
/// `stampRankOf` sets equal.
void requireAgentFilesNotNewer(
  ReleaseVersion? stamp,
  ReleaseVersion running, {
  required bool Function() hasFileDrift,
}) {
  if (stampRankOf(stamp, running, hasFileDrift: hasFileDrift) !=
      StampRank.above) {
    return;
  }
  throw MigrateFault(
    MigrateFaultCode.agentFilesNewer,
    'the agent files were written by Specstone $stamp, and this Specstone is '
    '$running; upgrade it',
    file: projectConfigPath,
    key: 'agent_files_version',
    run: const ['specstone upgrade'],
    rerun: true,
  );
}

bool _hasTreeMove(
  Directory root,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  if (twinNamesOf(ProjectConfig.read(root).targetNames).isEmpty) return false;
  final project = DocsProject.open(
    templates: templates,
    workingDirectory: root,
    homeDirectory: homeDirectory,
  );
  return treeMovesOf(
    docPathsOf(project.docsRoot, project.projectRoot),
    project.set,
    targetNames: project.targetNames,
  ).isNotEmpty;
}

bool _hasDocOffLayout(
  Directory root,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  final project = DocsProject.open(
    templates: templates,
    workingDirectory: root,
    homeDirectory: homeDirectory,
  );
  final report = runFormat<void>(
    project,
    Target(project.docsRoot, ''),
    check: true,
  );
  return report.files.any((file) => file.status == FileStatus.formatted);
}

/// Whether an agent file differs from what the binary writes, read as `check`
/// reads it.
///
/// Resolves the kept [packNames] at their carried versions: no pin is checked
/// and a removed pack is never loaded, so the read cannot throw before the
/// run choice.
bool _hasCheckedDrift(
  Directory root,
  TemplateResolver templates,
  Directory? homeDirectory,
  Iterable<String> packNames,
) {
  final projectRoot = Directory(root.resolveSymbolicLinksSync());
  final config = ProjectConfig.read(projectRoot);
  final set = templates.resolveCarried(
    packNames: packNames,
    homeDirectory: homeDirectory,
  );
  return hasCheckedAgentFileDrift(
    AgentFileInputs(
      projectRoot: projectRoot,
      cliVersion: specstoneVersion,
      codeRootFolders: codeFoldersOf(projectRoot, set, targets: config.targets),
      agentFileRoots: config.agentFileRoots,
      agentFileGroups: agentFileGroupsOf(config.agentFileGroups),
    ),
  );
}

bool _hasAgentFileDrift(
  Directory root,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  final projectRoot = Directory(root.resolveSymbolicLinksSync());
  final config = ProjectConfig.read(projectRoot);
  final set = templates.resolve(
    workingDirectory: projectRoot,
    homeDirectory: homeDirectory,
  );
  final inputs = AgentFileInputs(
    projectRoot: projectRoot,
    cliVersion: specstoneVersion,
    codeRootFolders: codeFoldersOf(projectRoot, set, targets: config.targets),
    agentFileRoots: config.agentFileRoots,
    agentFileGroups: agentFileGroupsOf(config.agentFileGroups),
  );
  return agentFileDrifts(inputs).isNotEmpty ||
      skillAndAgentFileDrifts(inputs).isNotEmpty ||
      unlistedGroupsOf(inputs).isNotEmpty;
}
