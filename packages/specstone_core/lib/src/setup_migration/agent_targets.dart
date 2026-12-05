import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/doc_lines.dart';
import 'package:specstone_core/src/consistency_check/models/yaml_entry.dart';
import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/document_writing/journal_bounds.dart'
    show skippedLineOf, writeRefusalOf;
import 'package:specstone_core/src/document_writing/models/path_move.dart';
import 'package:specstone_core/src/document_writing/move_journal.dart'
    show textHashOf;
import 'package:specstone_core/src/index_query/code_root_files.dart'
    show mentionScanFiles;
import 'package:specstone_core/src/plan_hash.dart';
import 'package:specstone_core/src/release_version.dart';
import 'package:specstone_core/src/rendering/line_ending.dart';
import 'package:specstone_core/src/rendering/models/line_ending.dart';
import 'package:specstone_core/src/setup_migration/agent_files.dart';
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/setup_migration/models/agent_drift.dart';
import 'package:specstone_core/src/setup_migration/models/agent_write.dart';
import 'package:specstone_core/src/setup_migration/models/code_file.dart';
import 'package:specstone_core/src/setup_migration/models/malformed_settings_file.dart';
import 'package:specstone_core/src/setup_migration/models/marker_scan.dart';
import 'package:specstone_core/src/setup_migration/models/rendered_file.dart'
    show AgentFolderGroup;
import 'package:specstone_core/src/setup_migration/models/skill_file_drift.dart';
import 'package:specstone_core/src/setup_migration/project_root.dart'
    show relativeFolderPath;
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart'
    show
        groupHoldsRootPath,
        planSkillAndAgentFiles,
        skillAndAgentFileDrifts,
        unofferedGroupsOf;
import 'package:specstone_core/src/setup_migration/tree_move.dart'
    show treeMovesOf;
import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/code_target.dart';
import 'package:specstone_core/src/templates/merged_set.dart';
import 'package:specstone_core/src/templates/project_config.dart'
    show isPortableCodeEntry;
import 'package:specstone_core/src/version.dart' show specstoneVersion;

const agentMdPath = '.specstone/AGENT.md';
const _cursorFolder = '.cursor';
const _specstoneEntryPrefix = 'specstone-';
const _gitEntry = '.git';
const _codeField = 'code';
const _docsFolder = 'docs/';
const _defaultInstructionName = 'AGENTS.md';
const _agentsLinePrefix = 'agent files: ';
const _malformedMessage =
    'the Specstone marker lines are malformed; repair the block by hand so '
    'the file holds one BEGIN line and one END line after it, or neither';
const _fenceMessage = 'close the code fence that opens on this line';
const _byteOrderMark = '﻿';
final _separators = RegExp(r'[/\\]');
final _beginToken = RegExp(r'<!-- BEGIN specstone v(\S+) -->');

/// Returns the nearest folder at or above [folder] holding a `.git` entry,
/// folder or file, or null when none does.
///
/// Starts no `git` process. A [folder] that does not exist walks up from its
/// nearest parent that does.
Directory? repositoryTopOf(Directory folder) {
  var current = _canonicalOf(folder);
  while (true) {
    final entry = current.uri.resolve(_gitEntry).toFilePath();
    if (FileSystemEntity.typeSync(entry, followLinks: false) !=
        FileSystemEntityType.notFound) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) return null;
    current = parent;
  }
}

/// Returns the folders of the code roots: [codeRoot] from [projectRoot], then
/// each of [codeEntries] from [codeRoot], each once.
///
/// An entry that is no relative `/` path ([isPortableCodeEntry]) names no
/// folder, as the code file lister reads it: a drive letter would throw on
/// Windows, and a `\` would turn into a `/` and reach a folder above the root.
List<Directory> codeRootFolders(
  Directory projectRoot, {
  required String codeRoot,
  required Iterable<String> codeEntries,
}) {
  final base = projectRoot.uri.resolveUri(Uri(path: '$codeRoot/'));
  final folders = <String, Directory>{};
  for (final uri in [
    base,
    for (final entry in codeEntries.where(isPortableCodeEntry))
      base.resolveUri(Uri(path: entry)),
  ]) {
    final folder = _canonicalOf(Directory.fromUri(uri));
    folders.putIfAbsent(folder.path, () => folder);
  }
  return folders.values.toList();
}

/// Returns the folders of the code roots: each of [targets]' code roots, then
/// each `code:` entry of that target's docs under [set], each folder once.
///
/// A shared doc's entries count for no target when [targets] holds two or more.
/// The one source of code roots for `check`, `chooseRun`, `init`, and upgrade.
List<Directory> codeFoldersOf(
  Directory projectRoot,
  MergedSet set, {
  required List<CodeTarget> targets,
}) {
  final entriesOf = _entriesByTarget(projectRoot, set, targets);
  final folders = <String, Directory>{};
  for (final target in targets) {
    for (final folder in codeRootFolders(
      projectRoot,
      codeRoot: target.codeRoot,
      codeEntries: entriesOf[target] ?? const {},
    )) {
      folders.putIfAbsent(folder.path, () => folder);
    }
  }
  return folders.values.toList();
}

/// Returns the code files of [targets], each as its path from the code root
/// of the target that lists it.
///
/// A target lists the files under the `code:` entries of its own docs, read
/// from its own root, or every file under its root when its docs list none
/// (`mentionScanFiles`); a file under the root of another target nested in its
/// own belongs to that target. A shared doc's entries count for no target when
/// [targets] holds two or more. A doc [moves] moves is read where the move
/// puts it.
List<CodeFile> codeFilesOf(
  Directory projectRoot,
  MergedSet set, {
  required List<CodeTarget> targets,
  List<PathMove> moves = const [],
}) {
  final entriesOf = _entriesByTarget(projectRoot, set, targets, moves);
  final docsRoot = Directory.fromUri(projectRoot.uri.resolve(_docsFolder));
  return [
    for (final target in targets)
      for (final path in mentionScanFiles(
        codeRootFolderOf(projectRoot, target),
        entriesOf[target] ?? const {},
        docsRoot: docsRoot,
        nestedRoots: nestedRootsOf(projectRoot, target, targets),
      ))
        CodeFile(root: codeRootFolderOf(projectRoot, target), path: path),
  ];
}

/// Returns the `code:` entries of each target's docs; a shared doc's entries
/// go to the one target of a single-target project.
Map<CodeTarget, Set<String>> _entriesByTarget(
  Directory projectRoot,
  MergedSet set,
  List<CodeTarget> targets, [
  List<PathMove> moves = const [],
]) {
  final entriesOf = <CodeTarget, Set<String>>{};
  for (final _CodeEntry(:target, :entry) in _codeEntriesOf(
    projectRoot,
    set,
    targetNames: targetNamesOf(targets),
    moves: moves,
  )) {
    final owner = _ownerOf(targets, target);
    if (owner != null) entriesOf.putIfAbsent(owner, () => {}).add(entry);
  }
  return entriesOf;
}

/// Returns the target the doc named [name] belongs to; a shared doc (null
/// [name]) belongs to the one target of a single-target project, else to none.
CodeTarget? _ownerOf(List<CodeTarget> targets, String? name) {
  if (name == null) {
    return twinNamesOf(targetNamesOf(targets)).isEmpty ? targets.first : null;
  }
  return targets.where((target) => target.name == name).firstOrNull;
}

/// A `code:` entry of a doc, and the target its path names; null for a shared
/// doc.
final class _CodeEntry {
  const new({required this.target, required this.entry});

  final String? target;
  final String entry;
}

/// Returns the `code:` entries of each doc whose type holds the `code` field,
/// in doc path order, with the target the doc's path names; null for a shared
/// doc.
///
/// A per-target doc still at its one-target path is read where the tree move
/// puts it ([treeMovesOf]), so the run that moves it already counts its
/// entries for the first target; a doc [moves] moves is read at its new path.
Iterable<_CodeEntry> _codeEntriesOf(
  Directory projectRoot,
  MergedSet set, {
  required List<String> targetNames,
  List<PathMove> moves = const [],
}) sync* {
  final docsRoot = Directory.fromUri(projectRoot.uri.resolve(_docsFolder));
  if (!docsRoot.existsSync()) return;
  final matcher = DocTypeMatcher(set, targetNames: targetNames);
  final prefixLength = docsRoot.uri.path.length;
  final docs = <String, File>{
    for (final entity in docsRoot.listSync(recursive: true, followLinks: false))
      if (entity is File && entity.path.endsWith('.md'))
        Uri.decodeComponent(entity.uri.path.substring(prefixLength)): entity,
  };
  final docPaths = docs.keys.toList()..sort(compareCodePoints);
  final landing = {
    for (final move in treeMovesOf(docPaths, set, targetNames: targetNames))
      move.from: move.to,
    for (final move in moves) move.from: move.to,
  };
  for (final docPath in docPaths) {
    final match = matcher.match(landing[docPath] ?? docPath);
    if (match is! MatchedDocType) continue;
    if (!match.docType.fields.any((field) => field.id == _codeField)) continue;
    final text = _decode(readPlanInput(docs[docPath]!));
    if (text == null) continue;
    for (final YamlEntry(:value) in docLinesOf(
      toLf(text),
    ).entriesOf(_codeField)) {
      if (value is String) yield _CodeEntry(target: match.target, entry: value);
    }
  }
}

/// What `init`, `migrate`, and `check` need to find the agent files.
final class AgentFileInputs {
  const new({
    required this.projectRoot,
    required this.cliVersion,
    required this.codeRootFolders,
    required this.agentFileRoots,
    required this.agentFileGroups,
  });

  /// The canonical project root.
  final Directory projectRoot;

  /// The running CLI's Version.
  final String cliVersion;

  /// The code root folders, from [codeRootFolders].
  final List<Directory> codeRootFolders;

  /// The tops `agent_file_roots` lists, each as a path from [projectRoot].
  final List<String> agentFileRoots;

  /// The folder groups `agent_file_groups` lists, offered at the project root.
  final List<AgentFolderGroup> agentFileGroups;
}

/// Returns the groups [names] name, in [names] order; a name no group has is
/// skipped.
List<AgentFolderGroup> agentFileGroupsOf(List<String> names) => [
  for (final name in names) ?AgentFolderGroup.ofConfigName(name),
];

/// Returns every drift of the agent files at the project root and at each
/// repository top, in the order of the files.
///
/// The one predicate `check` and `migrate` call: it is empty exactly when
/// [planAgentWrites] with `full: false` has nothing to do, bar a malformed
/// file and bar a folder group at the root that `agent_file_groups` does not
/// list: the plan writes that group whole, and no drift here names it. A file
/// whose real path lies outside the project root is no drift, since no run
/// writes it.
List<AgentDrift> agentFileDrifts(AgentFileInputs inputs) {
  final survey = _Survey.of(inputs);
  final root = _canonicalOf(inputs.projectRoot);
  final drifts = <AgentDrift>[];
  if (survey.agentMd.exists &&
      !survey.agentMd.matches &&
      _isWritable(root, survey.agentMd.realPath)) {
    drifts.add(
      const AgentDrift(
        path: agentMdPath,
        line: 1,
        kind: AgentDriftKind.agentMdStale,
      ),
    );
  }
  for (final folder in survey.folders) {
    // A top outside the project root is never listed, and a file no run
    // may write (outside the root or under `.git`) has no drift a run could
    // fix; a file that links into the project still has.
    if (folder.isUnlisted && !_isOutside(folder.path)) {
      drifts.add(
        AgentDrift(
          path: folder.path,
          line: 1,
          kind: AgentDriftKind.topUnlisted,
        ),
      );
    }
    for (final file in folder.files.where(
      (file) => file.exists && _isWritable(root, file.realPath),
    )) {
      drifts.addAll(
        file.drifts(
          isAgentMdMissing: !survey.agentMd.exists,
          isChecked: !folder.isUnlisted,
        ),
      );
    }
  }
  return drifts;
}

/// The agent file writes of one run.
final class AgentWritePlan {
  const new({
    required this.rootWrites,
    required this.topWrites,
    required this.agentFileRoots,
    required this.addedRoots,
    required this.writeSet,
    this.agentFileGroups = const [],
    this.addedGroups = const [],
    this.trash = const [],
    this.topTrash = const [],
    this.trashContents = const {},
    this.skipped = const [],
  });

  /// The writes at the project root, `.specstone/AGENT.md` first.
  final List<AgentWrite> rootWrites;

  /// The writes at repository tops.
  final List<AgentWrite> topWrites;

  /// The full new `agent_file_roots` list.
  final List<String> agentFileRoots;

  /// The tops this run lists for the first time, in [agentFileRoots] order.
  final List<String> addedRoots;

  /// The full new `agent_file_groups` list: the names the config lists, then
  /// each of [addedGroups].
  ///
  /// Empty unless given: only [planAgentWrites] builds the full list.
  final List<String> agentFileGroups;

  /// The groups this run offers at the project root for the first time, in
  /// [agentFileGroups] order; empty unless given.
  ///
  /// A group with a refused folder, or one that is no folder, is left out and
  /// offered again once the folder is fixed.
  final List<String> addedGroups;

  /// The canonical path of every agent file the plan writes and the place of
  /// every entry or file it moves to the trash, each inside the project root.
  ///
  /// A migrate records it with its journal, so a replay also admits these
  /// paths outside the journal's roots.
  final Set<String> writeSet;

  /// The path from the project root of each skill or agent entry or file the
  /// run moves to the trash, each place once.
  final List<String> trash;

  /// The paths of [trash] at a repository top, outside the project's commits.
  final List<String> topTrash;

  /// The files under each entry of [trash], by the entry's path.
  ///
  /// An entry missing here is one file.
  final Map<String, List<String>> trashContents;

  /// The warning line for each agent file the run would write but leaves,
  /// because its real path lies outside the project root or under `.git`.
  final List<String> skipped;

  /// The path from the project root of each file the run writes, the root's
  /// first.
  List<String> get paths => [
    for (final write in [...rootWrites, ...topWrites]) write.path,
  ];

  /// The path of each file under [trash], an entry's files in code point
  /// order.
  List<String> get trashFiles => [
    for (final entry in trash) ...trashFilesOf(entry),
  ];

  /// The path of each file under the [trash] entry [entry].
  List<String> trashFilesOf(String entry) => trashContents[entry] ?? [entry];

  /// The path of each file the run writes, then of each it moves to the trash.
  List<String> get listed => [...paths, ...trashFiles];

  /// The plan's `agent files:` line, empty when no file is written or trashed.
  String get line =>
      listed.isEmpty ? '' : '$_agentsLinePrefix${listed.length} files';

  /// The plan's offer line of each added group the run writes a file for, in
  /// [addedGroups] order.
  ///
  /// A group listed with nothing written would send the Owner to a key edit
  /// that leaves the files, so it takes no line.
  List<String> get offerLines {
    final written = [
      ...rootWrites.map((write) => write.path),
      ...trash.where((path) => !topTrash.contains(path)),
    ];
    return [
      for (final name in addedGroups)
        if (AgentFolderGroup.ofConfigName(name) case final group?
            when written.any((path) => groupHoldsRootPath(group, path)))
          _offerLineOf(name),
    ];
  }

  /// Whether the run writes or trashes no file and lists no new top or group.
  bool get isEmpty =>
      rootWrites.isEmpty &&
      topWrites.isEmpty &&
      trash.isEmpty &&
      addedRoots.isEmpty &&
      addedGroups.isEmpty;
}

String _offerLineOf(String group) =>
    'offers $group; to decline, add $group to agent_file_groups, delete its '
    'specstone- entries, commit, and run the dry run again';

/// Plans the agent file writes of [inputs].
///
/// [full] is the `init` upsert at the project root; otherwise the root and
/// each listed top only refresh what exists. An unlisted top always takes the
/// full upsert once, and so does each folder group at the root that
/// `agent_file_groups` does not list. Reads every file first.
///
/// Throws `MigrateFault` `agent_block_malformed`, naming every malformed file
/// with its first marker line, and every `.claude/settings.json` and
/// `.codex/hooks.json` no run can merge into, before it returns.
AgentWritePlan planAgentWrites(AgentFileInputs inputs, {required bool full}) {
  final skills = planSkillAndAgentFiles(inputs, full: full);
  final survey = _Survey.of(inputs)
    ..throwIfMalformed(settings: skills.malformedSettings);
  final root = _canonicalOf(inputs.projectRoot);
  final rootWrites = <AgentWrite>[];
  final topWrites = <AgentWrite>[];
  final added = <String>[];
  final skipped = <String>[];
  final writeSet = <String>{};
  var hasImport = false;
  for (final folder in survey.folders) {
    for (final file in folder.files) {
      final isUpsert = survey.isUpsert(folder, file, full: full);
      final text = file.nextText(isUpsert: isUpsert);
      final refusal = writeRefusalOf(file.realPath, projectRoot: root);
      if (refusal != null) {
        if (text != null) skipped.add(skippedLineOf(file.path, refusal));
        continue;
      }
      hasImport = hasImport || file.importsAfter(isUpsert: isUpsert);
      if (text == null) continue;
      writeSet.add(file.realPath);
      (folder.isTop ? topWrites : rootWrites).add(
        AgentWrite(
          path: file.path,
          text: text,
          isNew: !file.exists,
          before: file.current.hashOrNull,
          isAtTop: folder.isTop,
        ),
      );
    }
    if (folder.isUnlisted && !_isOutside(folder.path)) added.add(folder.path);
  }
  final agentMd = survey.agentMd;
  if (!agentMd.matches && (full || agentMd.exists || hasImport)) {
    final refusal = writeRefusalOf(agentMd.realPath, projectRoot: root);
    if (refusal == null) {
      writeSet.add(agentMd.realPath);
      rootWrites.insert(
        0,
        AgentWrite(
          path: agentMdPath,
          text: agentMdText,
          isNew: !agentMd.exists,
          before: agentMd.before,
          isAtTop: false,
        ),
      );
    } else {
      skipped.insert(0, skippedLineOf(agentMdPath, refusal));
    }
  }
  for (final write in skills.writes) {
    (write.isAtTop ? topWrites : rootWrites).add(write);
  }
  final trash = skills.trash;
  writeSet.addAll([
    for (final path in skills.writeSet) _realPathOf(_fileIn(root, path)),
    for (final path in trash) _placeOf(root, path),
  ]);
  final addedGroups = [
    for (final group in unofferedGroupsOf(inputs)) group.configName,
  ];
  return AgentWritePlan(
    rootWrites: rootWrites,
    topWrites: topWrites,
    agentFileRoots: [...inputs.agentFileRoots, ...added],
    addedRoots: added,
    agentFileGroups: [
      for (final group in inputs.agentFileGroups) group.configName,
      ...addedGroups,
    ],
    addedGroups: addedGroups,
    writeSet: writeSet,
    trash: trash,
    topTrash: [
      for (final path in trash)
        if (skills.topTrash.contains(path)) path,
    ],
    trashContents: {for (final path in trash) path: _filesUnder(root, path)},
    skipped: [...skipped, ...skills.skipped],
  );
}

/// Returns the `agent_files_version` a config written by a run that applies
/// [plan] to [inputs] holds: the running Version when the agent files end as
/// the CLI writes them, else [current], the key as it was.
///
/// The stamp never goes down: a [current] that ranks above the running Version
/// by the pair rule (`compareAsStamp`) stays; a dev stamp of the next line
/// ranks equal, so it gives way.
/// Reads [inputs] before any write: the end state is the drifts before the
/// run, minus the paths [plan] writes or trashes and the tops it lists.
ReleaseVersion? agentFilesStampAfter(
  AgentFileInputs inputs,
  AgentWritePlan plan, {
  required ReleaseVersion? current,
}) {
  if (current != null && current.compareAsStamp(runningVersion) > 0) {
    return current;
  }
  return _endsCurrent(inputs, plan) ? runningVersion : current;
}

/// The running CLI's Version.
final ReleaseVersion runningVersion =
    ReleaseVersion.tryParse(specstoneVersion) ??
    (throw StateError('specstoneVersion is no Version: $specstoneVersion'));

/// How an `agent_files_version` stamp ranks against a running Version.
enum StampRank { below, equal, above }

/// Ranks [stamp] against [running] by the Version order, except for a pair
/// `compareAsStamp` makes equal: the release-stamp side is equal, and the
/// dev-stamp side is equal while [hasFileDrift] is false, else above.
///
/// [hasFileDrift] is read for that one case alone. A null [stamp] is below.
StampRank stampRankOf(
  ReleaseVersion? stamp,
  ReleaseVersion running, {
  required bool Function() hasFileDrift,
}) {
  if (stamp == null) return StampRank.below;
  final order = stamp.compareTo(running);
  final isPair = order != 0 && stamp.compareAsStamp(running) == 0;
  if (isPair && order < 0) return StampRank.equal;
  if (isPair) return hasFileDrift() ? StampRank.above : StampRank.equal;
  return order > 0
      ? StampRank.above
      : order == 0
      ? StampRank.equal
      : StampRank.below;
}

/// The command that brings stale agent files back to what a binary writes.
enum AgentFixDirection { migrate, upgrade }

/// Returns [AgentFixDirection.upgrade] when [stamp] ranks [StampRank.above]
/// the running Version, else [AgentFixDirection.migrate].
///
/// Names the fix for files that differ, so the drift is given: a dev stamp of
/// the running Version's next line ranks above.
AgentFixDirection agentFixDirectionOf(ReleaseVersion? stamp) =>
    stampRankOf(stamp, runningVersion, hasFileDrift: () => true) ==
        StampRank.above
    ? AgentFixDirection.upgrade
    : AgentFixDirection.migrate;

bool _endsCurrent(AgentFileInputs inputs, AgentWritePlan plan) {
  final fixed = {...plan.paths, ...plan.trash, ...plan.trashFiles};
  final listed = plan.addedRoots.toSet();
  final left = [
    for (final AgentDrift(:path, :kind) in agentFileDrifts(inputs))
      if (!switch (kind) {
        // The importing file stays as it is; writing AGENT.md fixes it.
        AgentDriftKind.topUnlisted => listed.contains(path),
        AgentDriftKind.agentMdMissing => fixed.contains(agentMdPath),
        _ => fixed.contains(path),
      })
        path,
    for (final SkillFileDrift(:path) in skillAndAgentFileDrifts(inputs))
      if (!fixed.contains(path)) path,
  ];
  return left.isEmpty;
}

/// Returns the canonical path of the folder above [path], from [root], with
/// its name, so a link entry is never followed.
String _placeOf(Directory root, String path) {
  final file = _fileIn(root, path);
  return _fileIn(_canonicalOf(file.parent), file.uri.pathSegments.last).path;
}

/// Returns each file under the entry [path] from [root], by code point, or
/// [path] itself when it is a file, a link, or a folder holding none.
///
/// A link inside a folder counts as a file, and no link is followed.
List<String> _filesUnder(Directory root, String path) {
  final folder = _fileIn(root, path).path;
  if (FileSystemEntity.typeSync(folder, followLinks: false) !=
      FileSystemEntityType.directory) {
    return [path];
  }
  final prefixLength = Directory(folder).uri.path.length;
  final files = <String>[];
  for (final entity in Directory(
    folder,
  ).listSync(recursive: true, followLinks: false)) {
    if (entity is Directory) continue;
    files.add(
      '$path/${Uri.decodeComponent(entity.uri.path.substring(prefixLength))}',
    );
  }
  files.sort(compareCodePoints);
  return files.isEmpty ? [path] : files;
}

/// The state of `.specstone/AGENT.md`.
final class _AgentMd {
  const new({
    required this.realPath,
    required this.exists,
    required this.matches,
    this.before,
  });

  /// The canonical path of the file the run writes, every link resolved.
  final String realPath;

  final bool exists;
  final bool matches;

  /// The [textHashOf] of the existing file's text; null when it is missing.
  final String? before;
}

/// One agent file as found on disk, or as a full upsert would create it.
final class _AgentFile {
  new({
    required this.path,
    required this.realPath,
    required this.block,
    required this.expected,
    required this.current,
    required this.isImport,
    required this.isCursor,
  }) : scan = current == null ? null : scanMarkers(current);

  /// The path from the project root.
  final String path;

  /// The canonical path of the file the run writes, every link resolved.
  final String realPath;

  /// The block the CLI writes into this file.
  final String block;

  /// The whole text the CLI writes into a new file: [block], or the rules
  /// file with its frontmatter.
  final String expected;

  /// The file text, a leading byte order mark kept; null when it is missing.
  final String? current;
  final bool isImport;
  final bool isCursor;
  final MarkerScan? scan;

  bool get exists => current != null;

  bool get isMalformed => scan?.isMalformed ?? false;

  bool get _hasBlock => scan?.beginLine != null;

  /// Returns the new file text, or null when the file stays as it is.
  ///
  /// A missing file is created only when [isUpsert]; a file with no block
  /// gets one only then too.
  String? nextText({required bool isUpsert}) {
    final text = current;
    if (text == null) return isUpsert ? expected : null;
    if (isCursor) return _rewrittenCursor(text);
    if (!_hasBlock && !isUpsert) return null;
    return upsertBlock(text, block);
  }

  /// Whether the file holds an import block once the run has written.
  bool importsAfter({required bool isUpsert}) =>
      isImport && exists && (_hasBlock || isUpsert);

  /// Returns this file's drifts; the stale and missing ones only when
  /// [isChecked].
  Iterable<AgentDrift> drifts({
    required bool isAgentMdMissing,
    required bool isChecked,
  }) sync* {
    final marker = scan!;
    if (marker.isMalformed) {
      yield AgentDrift(
        path: path,
        line: marker.firstMarkerLine!,
        kind: marker.openFenceLine == null
            ? AgentDriftKind.markersMalformed
            : AgentDriftKind.codeFenceOpen,
      );
      return;
    }
    if (!isChecked) return;
    final begin = marker.beginLine;
    if (nextText(isUpsert: false) != null) {
      yield AgentDrift(
        path: path,
        line: _staleLine(begin),
        kind: AgentDriftKind.blockStale,
      );
    }
    if (isImport && begin != null && isAgentMdMissing) {
      yield AgentDrift(
        path: path,
        line: begin,
        kind: AgentDriftKind.agentMdMissing,
      );
    }
  }

  /// The BEGIN line when the block body differs, else 1 for a rules file
  /// whose frontmatter alone differs.
  int _staleLine(int? begin) {
    if (!isCursor) return begin!;
    return begin != null && upsertBlock(current!, block) != null ? begin : 1;
  }

  String? _rewrittenCursor(String text) {
    final bom = text.startsWith(_byteOrderMark) ? _byteOrderMark : '';
    final lf = toLf(text.substring(bom.length));
    if (_withoutVersion(lf) == _withoutVersion(expected)) return null;
    return '$bom${LineEnding.of(text).apply(expected)}';
  }

  static String _withoutVersion(String text) {
    for (final match in _beginToken.allMatches(text)) {
      if (ReleaseVersion.tryParse(match[1]!) != null) {
        return text.replaceRange(match.start, match.end, '');
      }
    }
    return text;
  }
}

/// One folder that takes agent files: the project root or a repository top.
final class AgentFileBase {
  const new({
    required this.path,
    required this.directory,
    required this.isTop,
    required this.isListed,
  });

  /// The path from the project root, empty for the root.
  final String path;

  /// The folder on disk, canonical for the root and each top.
  final Directory directory;
  final bool isTop;
  final bool isListed;

  bool get isUnlisted => isTop && !isListed;

  /// Whether the run may create files here.
  ///
  /// The root follows [full]; a listed top only refreshes; an unlisted top
  /// takes the full upsert once.
  bool isUpsert({required bool full}) => isTop ? !isListed : full;
}

/// Returns the project root first, then each qualifying repository top, in
/// code point order.
List<AgentFileBase> agentFileBasesOf(AgentFileInputs inputs) {
  final root = _canonicalOf(inputs.projectRoot);
  final listed = {
    for (final entry in inputs.agentFileRoots)
      _canonicalOf(Directory.fromUri(root.uri.resolveUri(Uri(path: '$entry/'))))
          .path,
  };
  return [
    AgentFileBase(path: '', directory: root, isTop: false, isListed: true),
    for (final MapEntry(key: path, value: top) in _qualifyingTops(
      root,
      inputs.codeRootFolders,
    ).entries)
      AgentFileBase(
        path: path,
        directory: top,
        isTop: true,
        isListed: listed.contains(top.path),
      ),
  ];
}

/// The agent files of one [AgentFileBase].
final class _Folder {
  const new({required this.base, required this.files});

  final AgentFileBase base;
  final List<_AgentFile> files;

  String get path => base.path;
  bool get isTop => base.isTop;
  bool get isUnlisted => base.isUnlisted;

  bool isUpsert({required bool full}) => base.isUpsert(full: full);

  _Folder withFiles(List<_AgentFile> files) =>
      _Folder(base: base, files: files);
}

/// The agent files of a run, read once, each real file once.
final class _Survey {
  const new(this.folders, this.agentMd, this._topUpserted);

  /// Reads the root first, then each qualifying top; a real file two folders
  /// reach keeps its first name only, so no two writes land on it.
  factory of(AgentFileInputs inputs) {
    final root = _canonicalOf(inputs.projectRoot);
    final _FilesOnce(:folders, :topUpserted) = _eachFileOnce([
      for (final base in agentFileBasesOf(inputs))
        _Folder(
          base: base,
          files: _filesIn(
            base.directory,
            base.path,
            root: root,
            cliVersion: inputs.cliVersion,
          ),
        ),
    ]);
    return _Survey(folders, _agentMdOf(root), topUpserted);
  }

  final List<_Folder> folders;
  final _AgentMd agentMd;

  /// The real paths of the kept files an unlisted top also names.
  final Set<String> _topUpserted;

  /// Whether the run may create [file] in [folder] or give it a block: by
  /// the folder's rule, or because an unlisted top names it too.
  bool isUpsert(_Folder folder, _AgentFile file, {required bool full}) =>
      folder.isUpsert(full: full) || _topUpserted.contains(file.realPath);

  /// Throws the `agent_block_malformed` fault when any file is malformed, or
  /// when any of [settings] is.
  void throwIfMalformed({List<MalformedSettingsFile> settings = const []}) {
    final faults = [
      for (final folder in folders)
        for (final file in folder.files)
          if (file.isMalformed)
            MigrateFault(
              MigrateFaultCode.agentBlockMalformed,
              file.scan!.openFenceLine == null
                  ? _malformedMessage
                  : _fenceMessage,
              file: file.path,
              line: file.scan!.firstMarkerLine,
              rerun: true,
            ),
      for (final MalformedSettingsFile(:path, :failure) in settings)
        MigrateFault(
          MigrateFaultCode.agentBlockMalformed,
          '$failure; repair the file by hand so it is one JSON object',
          file: path,
          rerun: true,
        ),
    ];
    if (faults.isEmpty) return;
    throw faults.first.copyWith(more: faults.skip(1).toList());
  }
}

/// The folders with each real file kept once, and the real paths a later
/// unlisted top names too.
final class _FilesOnce {
  const new({required this.folders, required this.topUpserted});

  final List<_Folder> folders;
  final Set<String> topUpserted;
}

/// Returns [folders] with each real file in the first folder that names it,
/// and the real paths of the kept files a later unlisted top names too.
_FilesOnce _eachFileOnce(List<_Folder> folders) {
  final seen = <String>{};
  final topUpserted = <String>{};
  final kept = <_Folder>[];
  for (final folder in folders) {
    final files = <_AgentFile>[];
    for (final file in folder.files) {
      if (seen.add(file.realPath)) {
        files.add(file);
      } else if (folder.isUnlisted) {
        topUpserted.add(file.realPath);
      }
    }
    kept.add(folder.withFiles(files));
  }
  return _FilesOnce(folders: kept, topUpserted: topUpserted);
}

/// Returns the qualifying repository tops of [folders], by their path from
/// [root], in code point order, each once.
///
/// A top qualifies unless its work tree holds [root].
Map<String, Directory> _qualifyingTops(
  Directory root,
  List<Directory> folders,
) {
  final tops = <String, Directory>{};
  for (final folder in folders) {
    final top = repositoryTopOf(folder);
    if (top == null) continue;
    final toRoot = relativeFolderPath(top, root);
    final path = relativeFolderPath(root, top);
    if (toRoot == null || path == null || !_isOutside(toRoot)) continue;
    // A top the config reader would refuse as an `agent_file_roots` entry.
    if (!isPortableCodeEntry(path)) continue;
    tops[path] = top;
  }
  final paths = tops.keys.toList()..sort(compareCodePoints);
  return {for (final path in paths) path: tops[path]!};
}

/// Whether the relative [path] leaves its start folder.
bool _isOutside(String path) => path == '..' || path.startsWith('../');

/// Whether a run may write the file at the canonical [path]: it lies inside
/// the canonical project [root] and below no `.git` entry.
bool _isWritable(Directory root, String path) =>
    writeRefusalOf(path, projectRoot: root) == null;

/// Whether the `.cursor` folder at [path] holds something besides what
/// Specstone writes: its `specstone-*` entries in `agents/` and the folders
/// they leave empty.
bool _holdsOwnerCursorContent(String path) {
  if (FileSystemEntity.typeSync(path) != FileSystemEntityType.directory) {
    return false;
  }
  return Directory(path).listSync(followLinks: false).any((entity) {
    final isAgents = entity is Directory && _nameOf(entity) == 'agents';
    return !isAgents || _holdsOwnerEntry(entity);
  });
}

bool _holdsOwnerEntry(Directory agents) => agents
    .listSync(followLinks: false)
    .any((entry) => !_nameOf(entry).startsWith(_specstoneEntryPrefix));

String _nameOf(FileSystemEntity entity) =>
    entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);

/// Returns the agent files of [folder], an existing file once per real file,
/// and the file a full upsert would create.
List<_AgentFile> _filesIn(
  Directory folder,
  String prefix, {
  required Directory root,
  required String cliVersion,
}) {
  final toRoot = relativeFolderPath(folder, root) ?? '.';
  final stem = toRoot == '.' ? '' : '$toRoot/';
  final importBlockText = importBlock(
    cliVersion: cliVersion,
    agentMdPath: '$stem$agentMdPath',
    projectDocPath: '$stem${_docsFolder}prds/PROJECT.md',
    goalDocPath: '$stem${_docsFolder}prds/GOAL.md',
    featuresDocPath: '$stem${_docsFolder}prds/FEATURES.md',
  );
  final inlineBlockText = inlineBlock(cliVersion: cliVersion);
  final namesByFile = <String, List<String>>{};
  for (final name in agentInstructionNames) {
    final file = _fileIn(folder, name);
    if (FileSystemEntity.typeSync(file.path) != FileSystemEntityType.file) {
      continue;
    }
    (namesByFile[file.resolveSymbolicLinksSync()] ??= []).add(name);
  }
  String pathOf(String name) => prefix.isEmpty ? name : '$prefix/$name';
  final files = <_AgentFile>[];
  for (final MapEntry(key: realPath, value: names) in namesByFile.entries) {
    final text = _readAgentText(_fileIn(folder, names.first));
    if (text == null) continue;
    final isImport = names.every(agentImportNames.contains);
    final block = isImport ? importBlockText : inlineBlockText;
    files.add(
      _AgentFile(
        path: pathOf(names.first),
        realPath: realPath,
        block: block,
        expected: block,
        current: text,
        isImport: isImport,
        isCursor: false,
      ),
    );
  }
  final hasInstruction = namesByFile.isNotEmpty;
  final hasCursorFolder = _holdsOwnerCursorContent(
    _fileIn(folder, _cursorFolder).path,
  );
  if (!hasInstruction && !hasCursorFolder) {
    files.add(
      _AgentFile(
        path: pathOf(_defaultInstructionName),
        realPath: _realPathOf(_fileIn(folder, _defaultInstructionName)),
        block: inlineBlockText,
        expected: inlineBlockText,
        current: null,
        isImport: false,
        isCursor: false,
      ),
    );
  }
  final cursor = _fileIn(folder, agentCursorPath);
  final cursorText = cursor.existsSync() ? _readAgentText(cursor) : null;
  if (cursor.existsSync() ? cursorText != null : hasCursorFolder) {
    files.add(
      _AgentFile(
        path: pathOf(agentCursorPath),
        realPath: _realPathOf(cursor),
        block: inlineBlockText,
        expected: cursorRulesText(cliVersion: cliVersion),
        current: cursorText,
        isImport: false,
        isCursor: true,
      ),
    );
  }
  return files;
}

_AgentMd _agentMdOf(Directory root) {
  final file = _fileIn(root, agentMdPath);
  final realPath = _realPathOf(file);
  if (!file.existsSync()) {
    return _AgentMd(realPath: realPath, exists: false, matches: false);
  }
  final bytes = readPlanInput(file);
  return _AgentMd(
    realPath: realPath,
    exists: true,
    matches: _sameBytes(bytes, utf8.encode(agentMdText)),
    before: textHashOf(utf8.decode(bytes, allowMalformed: true)),
  );
}

bool _sameBytes(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

File _fileIn(Directory folder, String relative) =>
    File.fromUri(folder.uri.resolveUri(Uri(pathSegments: relative.split('/'))));

/// Returns the real path of [file], every link on it resolved; a missing
/// file keeps its name under its folder's canonical path.
String _realPathOf(File file) => file.existsSync()
    ? file.resolveSymbolicLinksSync()
    : _fileIn(_canonicalOf(file.parent), file.uri.pathSegments.last).path;

/// Returns the canonical [folder], or its absolute normalized path when it
/// does not exist.
Directory _canonicalOf(Directory folder) {
  var existing = _withoutFinalSeparator(
    folder.absolute.uri.normalizePath().toFilePath(),
  );
  final missing = <String>[];
  while (FileSystemEntity.typeSync(existing) == FileSystemEntityType.notFound) {
    final parent = Directory(existing).parent.path;
    if (parent == existing) return Directory(existing);
    missing.add(existing.substring(parent.length).replaceAll(_separators, ''));
    existing = parent;
  }
  final resolved = Directory(existing).resolveSymbolicLinksSync();
  return Directory(
    missing.isEmpty
        ? resolved
        : _withoutFinalSeparator(
            [resolved, ...missing.reversed].join(Platform.pathSeparator),
          ),
  );
}

String _withoutFinalSeparator(String path) {
  final isRoot = path.length <= 1 || path.endsWith(r':\');
  return !isRoot && path.endsWith(Platform.pathSeparator)
      ? path.substring(0, path.length - 1)
      : path;
}

/// Returns [bytes] as text without a byte order mark, or null when they are
/// not UTF-8.
String? _decode(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return null;
  }
}

/// Returns the text of [file] with its byte order mark kept, or null when it
/// is not UTF-8.
String? _readAgentText(File file) {
  final bytes = readPlanInput(file);
  final text = _decode(bytes);
  final hasMark =
      bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF;
  return text == null ? null : (hasMark ? '$_byteOrderMark$text' : text);
}

extension on String? {
  /// The [textHashOf] of this text, or null for a missing file.
  String? get hashOrNull => switch (this) {
    final String text => textHashOf(text),
    null => null,
  };
}
