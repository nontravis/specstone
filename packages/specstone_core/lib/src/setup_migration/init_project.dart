import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/atomic_write.dart';
import 'package:specstone_core/src/doc_model/records_root.dart';
import 'package:specstone_core/src/document_writing/journal_bounds.dart'
    show requireWritableTarget;
import 'package:specstone_core/src/document_writing/move_journal.dart'
    show warnOnStderr;
import 'package:specstone_core/src/document_writing/new_doc.dart';
import 'package:specstone_core/src/document_writing/root_trust.dart';
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:specstone_core/src/setup_migration/agent_targets.dart';
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/setup_migration/models/rendered_file.dart'
    show AgentFolderGroup;
import 'package:specstone_core/src/setup_migration/project_files.dart';
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart'
    show codexTrustLine, holdsCodexHooks, skillFolderOf;
import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/code_target.dart';
import 'package:specstone_core/src/templates/merged_set.dart';
import 'package:specstone_core/src/templates/project_config.dart';
import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:specstone_core/src/version.dart';

/// What one `specstone init` call runs with.
final class InitRequest {
  const new({
    required this.workingDirectory,
    required this.homeDirectory,
    required this.templates,
    required this.out,
    this.warn = warnOnStderr,
    this.packs = const [],
  });

  /// The folder the new project root is taken from.
  final Directory workingDirectory;

  /// The personal pack home, or null.
  final Directory? homeDirectory;

  /// Loads the carried packs.
  final TemplateResolver templates;

  /// Where the run prints.
  final StringSink out;

  /// Reports one warning line, such as an agent file the run leaves outside
  /// the project root; writes it to stderr unless replaced.
  final void Function(String line) warn;

  /// The `--pack` values as given, repeats included; empty pins the default
  /// packs.
  final List<String> packs;
}

/// The packs a new project pins when no `--pack` names one.
const List<String> _defaultPacks = [corePackName, 'software-tech'];

/// The packs a new project pins.
final class _PinnedPacks {
  const new(this.names, this.basesOnly);

  /// Checks each of [requested] and follows `extends`.
  ///
  /// Throws `pack_not_found` for the first name in name order that no shipped
  /// or personal pack carries, and a pack's load fault for a manifest that does
  /// not load.
  factory of(
    List<String> requested,
    TemplateResolver templates, {
    required Directory? homeDirectory,
  }) {
    final named = requested.isEmpty ? _defaultPacks.toSet() : requested.toSet();
    _requireCarried(named, templates, homeDirectory);
    final pinned = {corePackName, ...named};
    final basesOnly = _followExtends(pinned, templates, homeDirectory);
    return _PinnedPacks(pinned.toList()..sort(compareCodePoints), basesOnly);
  }

  /// Every pinned pack, in code point order.
  final List<String> names;

  /// Each pack pinned only because a pinned pack extends it, mapped to that
  /// pack.
  final Map<String, String> basesOnly;
}

/// Throws `pack_not_found` for the first of [names], in name order, that no
/// shipped or personal pack carries.
void _requireCarried(
  Set<String> names,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  for (final name in names.toList()..sort(compareCodePoints)) {
    if (templates.carriesPack(name, homeDirectory: homeDirectory)) continue;
    throw TemplateFault(
      FaultCode.packNotFound,
      'no shipped or personal pack named $name',
      file: projectConfigPath,
      key: 'packs.$name',
    );
  }
}

/// Adds to [pinned] each pack a pinned pack extends, transitively, and returns
/// each added pack mapped to the pack that reached it.
///
/// A base no pack carries stays out, so the merged set's load raises
/// `extends_target_unknown` for it, as `migrate --add` does.
Map<String, String> _followExtends(
  Set<String> pinned,
  TemplateResolver templates,
  Directory? homeDirectory,
) {
  final basesOnly = <String, String>{};
  final pending = pinned.toList()..sort(compareCodePoints);
  for (var at = 0; at < pending.length; at++) {
    final pack = pending[at];
    final base = templates.availableManifests([
      pack,
    ], homeDirectory: homeDirectory)[pack]!.extendsPack;
    if (base == null ||
        !templates.carriesPack(base, homeDirectory: homeDirectory) ||
        !pinned.add(base)) {
      continue;
    }
    pending.add(base);
    basesOnly[base] = pack;
  }
  return basesOnly;
}

/// Runs `specstone init` and returns its exit status.
///
/// Takes the root from [rootThroughDocsLink] with no walk up, writes the drafts
/// and then the config, and keeps any draft that exists.
///
/// Throws `config_exists` for a root holding the config, `pack_not_found` for a
/// `--pack` name no pack carries, a pack's load fault for a pinned set that
/// does not load, and `output_not_writable` for an untrusted root or a file the
/// disk refuses. The pack faults come before the trust check.
Future<int> runInit(InitRequest request) async {
  final root = rootThroughDocsLink(request.workingDirectory);
  requireSpecstoneFolder(root);
  if (File.fromUri(root.uri.resolve(projectConfigPath)).existsSync()) {
    throw MigrateFault(
      MigrateFaultCode.configExists,
      'this folder is already a Specstone project; run specstone migrate to '
      'upgrade its packs',
      file: projectConfigPath,
    );
  }
  final pinned = _PinnedPacks.of(
    request.packs,
    request.templates,
    homeDirectory: request.homeDirectory,
  );
  final pinnedSet = request.templates.resolveCarriedPinned(
    packNames: pinned.names,
    homeDirectory: request.homeDirectory,
  );
  RootTrust.at(
    folder: _linkFolderOf(request.workingDirectory, root) ?? root,
    root: root,
    homeDirectory: request.homeDirectory,
  ).requireTrusted(projectConfigPath);
  return _scaffold(root, request, pinnedSet, pinned);
}

/// Returns [folder], canonical, when it is not [root], else null.
///
/// [root] is `rootThroughDocsLink(folder)`, canonical, which differs from the
/// folder exactly when the folder's `docs` link led to it.
Directory? _linkFolderOf(Directory folder, Directory root) {
  final own = Directory(folder.resolveSymbolicLinksSync());
  return own.path == root.path ? null : own;
}

/// Plans the agent files, writes each draft of [initDraftTypes], then the agent
/// files, then the config last.
///
/// Keeps each draft that already exists and names it `kept`; prints the config
/// line, one extends line per base in [pinned], and the Codex trust line last
/// when the plan writes `.codex/hooks.json`. Starts no git process, so the new
/// files stay untracked. Throws `agent_block_malformed` before the first write.
int _scaffold(
  Directory root,
  InitRequest request,
  PinnedSet pinnedSet,
  _PinnedPacks pinned,
) {
  final PinnedSet(:set, :pins) = pinnedSet;
  final agentInputs = _agentInputsOf(root, set);
  final agentPlan = planAgentWrites(agentInputs, full: true);
  final stamp = agentFilesStampAfter(agentInputs, agentPlan, current: null);
  agentPlan.skipped.forEach(request.warn);
  final docsRoot = Directory.fromUri(root.uri.resolve('docs/'));
  for (final docType in initDraftTypes(set)) {
    final path = docType.path;
    if (path == null) continue;
    final file = fileOfDocPath(path, docsRoot: docsRoot, projectRoot: root);
    if (file.existsSync()) {
      request.out.writeln('kept docs/$path: exists');
      continue;
    }
    _writeNew(root, file, skeletonOf(docType, docType.id), shown: 'docs/$path');
    request.out.writeln('created docs/$path (draft)');
  }
  _writeAgentFiles(root, agentPlan, request.out);
  _writeNew(
    root,
    File.fromUri(root.uri.resolve(projectConfigPath)),
    configText(
      pins,
      agentFileRoots: agentPlan.agentFileRoots,
      agentFileGroups: agentPlan.agentFileGroups,
      agentFilesVersion: stamp,
    ),
    shown: projectConfigPath,
  );
  final list = [
    for (final name in pinNamesInConfigOrder(pins.keys)) '$name ${pins[name]}',
  ].join(', ');
  request.out.writeln('created $projectConfigPath: $list');
  final basesByName = pinned.basesOnly.keys.toList()..sort(compareCodePoints);
  for (final base in basesByName) {
    request.out.writeln(
      'pinned $base ${pins[base]}: ${pinned.basesOnly[base]} extends it',
    );
  }
  if (holdsCodexHooks(agentPlan.paths)) request.out.writeln(codexTrustLine);
  return 0;
}

/// Returns the agent file inputs of a new project at [root].
AgentFileInputs _agentInputsOf(Directory root, MergedSet set) {
  final projectRoot = Directory(root.resolveSymbolicLinksSync());
  return AgentFileInputs(
    projectRoot: projectRoot,
    cliVersion: specstoneVersion,
    codeRootFolders: codeFoldersOf(
      projectRoot,
      set,
      targets: const [CodeTarget(null, codeRoot: '.')],
    ),
    agentFileRoots: const [],
    agentFileGroups: AgentFolderGroup.values,
  );
}

/// Writes each file of [plan] and prints `created <path>` or `updated <path>`,
/// then one `created <folder>: <n> files` line per skill or agent folder.
///
/// A symbolic-link instruction file is written through to its target, so the
/// path stays a link.
void _writeAgentFiles(Directory root, AgentWritePlan plan, StringSink out) {
  final counts = <String, int>{};
  for (final write in [...plan.rootWrites, ...plan.topWrites]) {
    _writeNew(
      root,
      File(
        '${root.path}${Platform.pathSeparator}'
        '${write.path.split('/').join(Platform.pathSeparator)}',
      ),
      write.text,
      shown: write.path,
      followLink: true,
    );
    final folder = skillFolderOf(write.path);
    if (folder == null) {
      out.writeln('${write.isNew ? 'created' : 'updated'} ${write.path}');
    } else {
      counts.update(folder, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  for (final MapEntry(:key, :value) in counts.entries) {
    out.writeln('created $key: $value files');
  }
}

/// Writes [text] to [file] of the project at [root], creating its folders.
///
/// Writes through a symbolic link when [followLink]. A file that leads outside
/// the project or docs root, or into `.git`, is refused before any folder is
/// made. Throws [RenderFault] `output_not_writable` naming [shown], the file's
/// ProjectPath, when the disk refuses.
void _writeNew(
  Directory root,
  File file,
  String text, {
  required String shown,
  bool followLink = false,
}) {
  try {
    final target = followLink && _isLink(file)
        ? File(file.resolveSymbolicLinksSync())
        : file;
    requireWritableTarget(
      target.path,
      projectRoot: root,
      docsRoot: Directory.fromUri(root.uri.resolve('docs/')),
    );
    file.parent.createSync(recursive: true);
    writeFileAtomic(target, utf8.encode(text));
  } on FileSystemException catch (error) {
    throw RenderFault(
      RenderFaultCode.outputNotWritable,
      'cannot write $shown: ${error.osError?.message ?? error.message}',
    );
  }
}

bool _isLink(File file) =>
    FileSystemEntity.typeSync(file.path, followLinks: false) ==
    FileSystemEntityType.link;
