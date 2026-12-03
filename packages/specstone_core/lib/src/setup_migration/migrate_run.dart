import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/check_run.dart';
import 'package:specstone_core/src/doc_model/doc_link.dart';
import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:specstone_core/src/document_writing/move_journal.dart';
import 'package:specstone_core/src/document_writing/owner_confirmation.dart';
import 'package:specstone_core/src/document_writing/root_trust.dart';
import 'package:specstone_core/src/git_process.dart';
import 'package:specstone_core/src/index_query/doc_index.dart' show DocIndex;
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/plan_hash.dart';
import 'package:specstone_core/src/rendering/generated_blocks.dart'
    show GeneratorRegistry;
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:specstone_core/src/setup_migration/claude_settings.dart'
    show SpecstoneHookFile;
import 'package:specstone_core/src/setup_migration/git_gate.dart';
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/setup_migration/models/git_commit.dart';
import 'package:specstone_core/src/setup_migration/models/migrate_root.dart';
import 'package:specstone_core/src/setup_migration/old_plugin.dart';
import 'package:specstone_core/src/setup_migration/project_root.dart';
import 'package:specstone_core/src/setup_migration/run_kind.dart';
import 'package:specstone_core/src/setup_migration/run_plan.dart';
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart'
    show codexTrustLine, holdsCodexHooks;
import 'package:specstone_core/src/setup_migration/upgrade_plan.dart';
import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/pack_manifest.dart';
import 'package:specstone_core/src/templates/project_config.dart';
import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';

/// Opens the `owner_terminal_required` message of an apply.
const _applyRefusal = 'migrate applies only';

/// What one `specstone migrate` call runs with.
final class MigrateRequest {
  const new({
    required this.workingDirectory,
    required this.homeDirectory,
    required this.templates,
    required this.generators,
    required this.dryRun,
    required this.confirmation,
    required this.readLine,
    required this.out,
    this.asJson = false,
    this.planHash,
    this.addedPacks = const [],
    this.removedPacks = const [],
    this.runGit = runRealGit,
    this.warn = warnOnStderr,
    this.say = warnOnStderr,
    this.warningLog,
    this.environment = const {},
  });

  /// The folder the project root is searched from.
  final Directory workingDirectory;

  /// The personal pack home, or null.
  final Directory? homeDirectory;

  /// Loads the carried packs.
  final TemplateResolver templates;

  /// The generators a `regenerate` step runs, keyed by kind.
  final GeneratorRegistry<DocIndex> generators;

  /// Whether to print the plan and write nothing.
  final bool dryRun;

  /// How the Owner confirms the apply: at the terminal's `y`, or `--yes`.
  final OwnerConfirmation confirmation;

  /// Reads one line of the Owner's answer, or null at the end of input.
  final String? Function() readLine;

  /// Where the plan and the result print.
  final StringSink out;

  /// Whether the plan prints as one JSON object on [out], at the run's end;
  /// the prompt, the plan text before it, the commit lines, and the closing
  /// line then go to [say].
  final bool asJson;

  /// The hash on the `plan <hash>` line of the dry run the Owner saw; under
  /// `--yes` the run applies only a plan with this hash.
  final String? planHash;

  /// The pack names `--add` gave, in any order and with repeats; the run
  /// reads them deduplicated, in code point order.
  final List<String> addedPacks;

  /// The pack names `--remove` gave, in any order and with repeats; the run
  /// reads them deduplicated, in code point order.
  final List<String> removedPacks;

  /// Starts `git`; replaced in tests.
  final RunGit runGit;

  /// Reports one warning line, such as an agent file the run leaves outside
  /// the project root; writes it to stderr unless replaced. Carries warnings
  /// only, and is not called when [warningLog] is set.
  final void Function(String line) warn;

  /// Reports one progress line, such as the prompt or a commit line, under
  /// `--json`; writes it to stderr unless replaced.
  final void Function(String line) say;

  /// The caller's list of warnings, or null; when set, every warning line is
  /// appended to it instead of calling [warn], and the plan object holds it.
  final List<String>? warningLog;

  /// The process environment, where `CLAUDE_CONFIG_DIR` is read from.
  final Map<String, String> environment;
}

/// Runs `specstone migrate` and returns its exit status.
///
/// An upgrade run, with or without `--dry-run`, checks trust and git
/// first, then prints the plan; bare `migrate` applies it on the Owner's `y`,
/// or under `--yes` with no prompt, after checking git again. Only a run that
/// writes refuses a dirty tree; a dry run on one says so on its last line.
///
/// A shipped pin below its floor throws `pack_pin_below_floor` before the
/// journal replay and the run choice, a pending journal included.
///
/// A pending journal is finished first: a document-writing journal is
/// replayed before the git checks, and a migrate journal is resumed with no
/// second `y`. A dry run replays nothing: it refuses a document-writing
/// journal the replay would refuse, and refuses `working_tree_dirty` while one
/// has a step left; a journal with none left goes on to the git checks.
///
/// With [MigrateRequest.addedPacks] or [MigrateRequest.removedPacks], the run
/// is an upgrade, and the names are checked after the run kind and before the
/// trust and git checks: a pending journal throws [MigrateUsageError], then a
/// name both lists give, then, per added name in code point order, an already
/// pinned pack throws it and a pack no shipped pack or home folder carries
/// throws `pack_not_found`, then, per removed name, `prd-core`, a pack not
/// pinned, and a pack a pin left extends throw it. These checks never load a
/// removed pin; the plan refuses, with [MigrateUsageError] before it prints, a
/// doc the packs left do not declare (`planUpgradeRun`).
///
/// Throws a `SpecstoneFault` for a run refused by the root, the git checks, or
/// the plan, before anything prints. In text mode the terminal refusal, the
/// git checks after the `y`, and the faults of applying (index, render) follow
/// the printed plan or the listed steps; under `--json` no plan object prints
/// before a fault. A `git add` or `git commit` that fails,
/// or a git that cannot start past the git checks, throws `MigrateFault`
/// `git_failed`, and the journal stays.
Future<int> runMigrate(MigrateRequest request) =>
    _mappingGitFailures(() => _migrate(request));

/// Runs [run], mapping a git failure to the fault a migrate run raises.
///
/// A [GitCommandFailed], or a [ProcessException] from a git that cannot start
/// past the git checks, becomes `git_failed`; the checks map their own to
/// `git_work_tree_required`.
Future<int> _mappingGitFailures(Future<int> Function() run) async {
  try {
    return await run();
  } on GitCommandFailed catch (error) {
    throw _gitFailed('git ${error.verb}', error.line);
  } on ProcessException catch (error) {
    throw _gitFailed(
      ['git', ...error.arguments.take(1)].join(' '),
      'cannot start git: ${error.message}',
    );
  }
}

MigrateFault _gitFailed(String command, String line) => MigrateFault(
  MigrateFaultCode.gitFailed,
  '$command failed: $line; fix the cause, then finish the run '
  '$ownerConfirmationWays',
  run: const [_migrateCommand],
);

Future<int> _migrate(MigrateRequest request) async {
  final MigrateRoot(:root, :linkFolder) = locateMigrateRoot(
    request.workingDirectory,
  );
  _warnOldPlugin(request, root);
  final trust = _trustOf(root, linkFolder, request);
  requireSpecstoneFolder(root);
  _requirePinsAtFloor(request, root);
  final changes = _PackChanges(
    added: _sortedUnique(request.addedPacks),
    removed: _sortedUnique(request.removedPacks),
  );
  if (!MoveJournal.pendingMigrate(root) && MoveJournal.pending(root)) {
    // The name checks come before the replay and the git checks.
    if (!changes.isEmpty) {
      _checkPinChanges(
        request,
        root,
        _chooseRun(request, root, changes),
        changes,
      );
    }
    final target = _targetOf(root, request, trust)..requireTrusted();
    if (request.dryRun) {
      // Reads the journal and its cursor only, so a dry run refuses one that
      // does not parse as the replay does, and writes nothing.
      if (MoveJournal.remaining(target).isNotEmpty) {
        throw MigrateFault(
          MigrateFaultCode.workingTreeDirty,
          'the move journal (${MoveJournal.journalPath}) has steps left; '
          'finish the move, commit it, and plan again',
          run: const [_migrateCommand],
        );
      }
    } else {
      MoveJournal.replay(target);
    }
    requireGitWorkTree(root, request.runGit);
    if (!request.dryRun) requireCleanWorkTree(root, request.runGit);
  }
  final kind = _chooseRun(request, root, changes);
  _checkPinChanges(request, root, kind, changes);
  switch (kind) {
    case RunKind.none:
      _printPlan(request, _nothingToMigrate);
      _printPlanObject(request, _nothingToMigrate, const PlanLists());
      return 0;
    case RunKind.upgrade:
      return await _plannedRun(
        request,
        root,
        linkFolder: linkFolder,
        changes: changes,
      );
    case RunKind.resume:
      return await _resume(request, root, trust);
  }
}

const _nothingToMigrate = 'nothing to migrate\n';

/// Throws `pack_pin_below_floor` for a pin of [root] under a floor of the
/// request's resolver.
///
/// It runs before the journal replay, which writes before [chooseRun] runs. A
/// root with no `.specstone/config.yaml`, such as one a journal alone marks,
/// has no pins to judge.
void _requirePinsAtFloor(MigrateRequest request, Directory root) {
  if (!File.fromUri(root.uri.resolve(projectConfigPath)).existsSync()) return;
  request.templates.requireAtFloor(ProjectConfig.read(root).pins);
}

RunKind _chooseRun(
  MigrateRequest request,
  Directory root,
  _PackChanges changes,
) => chooseRun(
  root,
  templates: request.templates,
  homeDirectory: request.homeDirectory,
  hasPinChanges: !changes.isEmpty,
  removedPacks: changes.removed,
);

List<String> _sortedUnique(List<String> names) =>
    {...names}.toList()..sort(compareCodePoints);

/// The names `--add` and `--remove` gave, sorted with no repeat.
final class _PackChanges {
  const new({required this.added, required this.removed});

  final List<String> added;
  final List<String> removed;

  bool get isEmpty => added.isEmpty && removed.isEmpty;
}

/// Refuses the names of [changes] a run cannot take, before any trust or git
/// check.
///
/// A [RunKind.resume] [kind] throws [MigrateUsageError]; then a name both
/// lists give; then the added names, then the removed names, as
/// [_checkAddedPacks] and [_checkRemovedPacks] give.
void _checkPinChanges(
  MigrateRequest request,
  Directory root,
  RunKind kind,
  _PackChanges changes,
) {
  if (changes.isEmpty) return;
  if (kind == RunKind.resume) {
    throw MigrateUsageError(
      'finish the pending migrate run first\n${runLine(_migrateCommand)}',
    );
  }
  for (final name in changes.added) {
    if (changes.removed.contains(name)) {
      throw MigrateUsageError('$name is in both --add and --remove');
    }
  }
  final config = ProjectConfig.read(root);
  _checkAddedPacks(request, config, changes.added);
  _checkRemovedPacks(request, config, changes);
}

/// Throws, per [added] name, [MigrateUsageError] for a pinned pack and
/// `pack_not_found` for a pack that nothing carries.
void _checkAddedPacks(
  MigrateRequest request,
  ProjectConfig config,
  List<String> added,
) {
  for (final name in added) {
    final pin = config.pins[name];
    if (pin != null) {
      throw MigrateUsageError(
        '$name is already pinned at $pin\n${runLine(_migrateCommand)}',
      );
    }
    if (!request.templates.carriesPack(
      name,
      homeDirectory: request.homeDirectory,
    )) {
      throw TemplateFault(
        FaultCode.packNotFound,
        'no shipped or personal pack named $name',
        file: projectConfigPath,
        key: 'packs.$name',
      );
    }
  }
}

/// Refuses, per removed name of [changes] in order, `prd-core`, a pack
/// [config] does not pin, and a pack a pin left after the run extends.
///
/// The pins left are the pins of [config] less the removed names, plus the
/// added ones; a removed pin's manifest is never loaded. The docs the packs
/// left cannot hold are refused by the plan.
void _checkRemovedPacks(
  MigrateRequest request,
  ProjectConfig config,
  _PackChanges changes,
) {
  if (changes.removed.isEmpty) return;
  final left = {
    ...config.pins.keys,
    ...changes.added,
  }.difference(changes.removed.toSet()).toList()..sort(compareCodePoints);
  final manifests = request.templates.availableManifests(
    left,
    homeDirectory: request.homeDirectory,
  );
  for (final name in changes.removed) {
    _requireRemovable(name, config, left, manifests);
  }
}

/// Throws [MigrateUsageError] when [name] is `prd-core`, no pin of [config], or
/// extended by a pack of [left], whose manifests are [manifests].
void _requireRemovable(
  String name,
  ProjectConfig config,
  List<String> left,
  Map<String, PackManifest> manifests,
) {
  if (name == corePackName) {
    throw MigrateUsageError('$name stays pinned in every project');
  }
  if (!config.pins.containsKey(name)) {
    throw MigrateUsageError('$name is not pinned');
  }
  for (final pin in left) {
    if (manifests[pin]!.extendsPack == name) {
      throw MigrateUsageError(
        '$pin extends $name; remove $pin too, or keep $name',
      );
    }
  }
}

/// Reports one warning [line] of [request]: appended to its warning log when
/// it has one, else passed to its `warn`.
void _warn(MigrateRequest request, String line) {
  final log = request.warningLog;
  if (log == null) {
    request.warn(line);
  } else {
    log.add(line);
  }
}

/// Reports on [request]'s warnings that the old Claude Code plugin is on.
void _warnOldPlugin(MigrateRequest request, Directory root) {
  if (oldPluginEnabled(
    projectRoot: root,
    environment: request.environment,
    home: request.homeDirectory,
  )) {
    _warn(request, _oldPluginLine);
  }
}

const _oldPluginLine =
    'specstone: the Specstone plugin for Claude Code is still on; its hook '
    'now comes from .claude/settings.json; uninstall it\n'
    'run: claude plugin uninstall specstone@specstone';

/// Returns the trust of [root], reached through the `docs` link of
/// [linkFolder], or found itself when that is null.
RootTrust _trustOf(
  Directory root,
  Directory? linkFolder,
  MigrateRequest request,
) => RootTrust.at(
  folder: linkFolder ?? root,
  root: root,
  homeDirectory: request.homeDirectory,
);

/// Prints the plan of an upgrade run after the preflight, and applies it on the
/// Owner's `y`, or under `--yes` with no prompt.
///
/// After the `y` or the `--plan` check the run checks the clean tree again and
/// plans again, since the Owner may read the plan for minutes: a dirty tree, or
/// a new plan that hashes differently from the one shown (an input edited,
/// deleted, or added), refuses `working_tree_dirty` with nothing written. A
/// commit that leaves every input as it was does not refuse; the run then
/// reads HEAD as each commit step's `base`. [linkFolder] is the folder whose
/// `docs` link led to [root], or null.
Future<int> _plannedRun(
  MigrateRequest request,
  Directory root, {
  required Directory? linkFolder,
  required _PackChanges changes,
}) async {
  final trust = _trustOf(root, linkFolder, request);
  _preflight(request, root, trust, checksCleanTree: !request.dryRun);
  final isTreeDirty = request.dryRun && isWorkTreeDirty(root, request.runGit);
  // The shown plan and the plan before the apply read one index.
  final index = RegenerationIndex();
  try {
    final plan = _planOf(request, root, changes, index);
    _nameSkipped(request, plan);
    final planText = plan.toText();
    if (request.dryRun) {
      _printDryRun(
        request,
        planText,
        plan.inputs,
        plan.lists,
        isTreeDirty: isTreeDirty,
      );
      return 0;
    }
    _printPlan(request, planText);
    request.confirmation.refuseIfMissing(
      _applyRefusal,
      run: _applyCommandOf(request),
    );
    if (request.confirmation.prompts) {
      // Under `--json` the plan object waits for the run's end, so the Owner
      // reads the plan here, before the `y`.
      if (request.asJson) _say(request, planText);
      MoveJournal.requireHomeFolder(request.homeDirectory, root);
      _say(request, 'apply? [y/N] ', endsLine: false);
      final answer = request.readLine()?.trim();
      if (answer != 'y') {
        _printPlanObject(request, planText, plan.lists);
        return 0;
      }
    } else {
      _requireSeenPlan(request, planText, plan.inputs);
    }
    requireCleanWorkTree(root, request.runGit);
    final applied = _replanMatching(request, root, plan, changes, index);
    final base = headSha(root, request.runGit);
    final steps = applied.journalSteps(base: base, projectRoot: root);
    MoveJournal(steps).run(
      _targetOf(root, request, trust, agentFiles: applied.agentFiles?.writeSet),
    );
    _printCommits(request, root, steps.whereType<CommitStep>().toList());
    _printCodexTrustLine(request, applied.agentFiles?.paths ?? const []);
    final run = await _printClosingLine(request, root);
    _printPlanObject(request, planText, plan.lists, run: run);
    return 0;
  } finally {
    index.close();
  }
}

/// Plans again and returns the new plan when it hashes as [shown] does.
///
/// The new plan reads the docs through [index], the one [shown] built, so a
/// `regenerate` step indexes them once per run; a doc edited since changes the
/// plan's inputs and is refused as below.
///
/// Throws [MigrateFault] `working_tree_dirty` otherwise, naming the first
/// input that differs, or the plan alone when only its text does. A new plan
/// that cannot read an input, a [FileSystemException], [TemplateFault], or
/// [RenderFault], refuses the same way, naming the path or file the failure
/// gives, else the first input whose read failed, else the plan alone: an
/// unreadable doc's [RenderFault] carries no file. A [MigrateFault] from the
/// planner passes unchanged, with its own code as the first plan would.
RunPlan _replanMatching(
  MigrateRequest request,
  Directory root,
  RunPlan shown,
  _PackChanges changes,
  RegenerationIndex index,
) {
  final recorder = PlanInputs(root);
  final RunPlan fresh;
  try {
    fresh = recorder.collect(() => _planOf(request, root, changes, index));
  } on FileSystemException catch (error) {
    throw _inputChanged(request, _fromRoot(root, error.path));
  } on TemplateFault catch (fault) {
    throw _inputChanged(request, fault.file ?? recorder.firstUnreadable);
  } on RenderFault catch (fault) {
    throw _inputChanged(request, fault.file ?? recorder.firstUnreadable);
  }
  final freshHash = planHashOf(fresh.toText(), fresh.inputs);
  if (freshHash == planHashOf(shown.toText(), shown.inputs)) return fresh;
  throw _inputChanged(request, shown.inputs.firstDifferenceFrom(fresh.inputs));
}

/// Returns the refusal for a plan whose [input] changed while it was shown,
/// or the plan itself when [input] is null or empty; it names the dry run.
MigrateFault _inputChanged(MigrateRequest request, String? input) {
  final changed = input == null || input.isEmpty
      ? 'the plan'
      : '$input, an input of the plan,';
  return MigrateFault(
    MigrateFaultCode.workingTreeDirty,
    '$changed changed while the plan was shown; plan again from it',
    run: [_dryRunCommandOf(request)],
  );
}

/// Returns the `/`-separated path of [absolute] from [root], [absolute] itself
/// when it lies outside, or null when it is null.
String? _fromRoot(Directory root, String? absolute) =>
    absolute == null ? null : pathFromRoots(absolute, [root.absolute.path]);

/// Refuses, in order and before any plan, roots that wait for the Owner's
/// trust record, a [root] outside a git work tree, and, when [checksCleanTree],
/// a dirty work tree.
///
/// The dry run and the apply of an upgrade and a resume share it; a resume
/// leaves the clean-tree check off, since its stopped run left the tree dirty,
/// and a dry run does too, since it writes nothing.
void _preflight(
  MigrateRequest request,
  Directory root,
  RootTrust trust, {
  required bool checksCleanTree,
}) {
  trust.requireTrusted(MoveJournal.journalPath);
  requireGitWorkTree(root, request.runGit);
  if (checksCleanTree) requireCleanWorkTree(root, request.runGit);
}

/// Names on [request]'s warnings each agent file [plan] leaves because its
/// real path lies outside the project root, then each of the plan's own
/// warnings, one line each.
void _nameSkipped(MigrateRequest request, RunPlan plan) {
  for (final line in plan.agentFiles?.skipped ?? const <String>[]) {
    _warn(request, line);
  }
  for (final line in plan.warnings) {
    _warn(request, line);
  }
}

RunPlan _planOf(
  MigrateRequest request,
  Directory root,
  _PackChanges changes,
  RegenerationIndex index,
) => planUpgradeRun(
  root,
  templates: request.templates,
  homeDirectory: request.homeDirectory,
  addedPacks: changes.added,
  removedPacks: changes.removed,
  generators: request.generators,
  regenerationIndex: index,
);

/// Finishes the migrate journal a stopped run left, with no second `y`: the
/// Owner's first `y` approved its steps.
///
/// A resume, bare or dry, checks trust, the git work tree, and the version
/// first, as its commits need them; the stopped run leaves the tree dirty, so
/// it is not checked.
Future<int> _resume(
  MigrateRequest request,
  Directory root,
  RootTrust trust,
) async {
  _preflight(request, root, trust, checksCleanTree: false);
  final target = _targetOf(root, request, trust);
  final inputs = PlanInputs(root);
  final planText = inputs.collect(() {
    final listing = StringBuffer()
      ..writeln('pending migration: ${root.path} (${MoveJournal.journalPath})')
      ..writeln('remaining steps:');
    for (final step in MoveJournal.remaining(target)) {
      listing.writeln('  ${step.describe()}');
    }
    return listing.toString();
  });
  if (request.dryRun) {
    _printDryRun(
      request,
      planText,
      inputs,
      const PlanLists(),
      isTreeDirty: false,
    );
    return 0;
  }
  _printPlan(request, planText);
  request.confirmation.refuseIfMissing(
    _applyRefusal,
    run: _applyCommandOf(request),
  );
  if (!request.confirmation.prompts) {
    _requireSeenPlan(request, planText, inputs);
  }
  final steps = MoveJournal.read(target)!;
  MoveJournal.replay(target);
  _printCommits(request, root, steps.whereType<CommitStep>().toList());
  _printCodexTrustLine(
    request,
    _writtenProjectPathsOf(
      steps,
      root,
      ProjectConfig.read(root).agentFileRoots,
    ),
  );
  final run = await _printClosingLine(request, root);
  _printPlanObject(request, planText, const PlanLists(), run: run);
  return 0;
}

/// Prints [planText] as text; under `--json` nothing, as
/// [_printPlanObject] prints the plan at the run's end.
void _printPlan(MigrateRequest request, String planText) {
  if (!request.asJson) request.out.write(planText);
}

/// Prints the one `--json` plan object: [planText], `dirty` when [isTreeDirty]
/// is not null, the path [lists] the count lines leave out, `run` when [run]
/// is not null, and `warnings` last, the request's warning log when it has one.
void _printPlanObject(
  MigrateRequest request,
  String planText,
  PlanLists lists, {
  bool? isTreeDirty,
  List<String>? run,
}) {
  if (!request.asJson) return;
  request.out.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'plan': planText,
      'dirty': ?isTreeDirty,
      ...lists.toJson(),
      'run': ?run,
      'warnings': ?request.warningLog,
    }),
  );
}

/// Prints the plan closed by its `plan <hash>` line over [inputs], as
/// [_printPlan] or, under `--json`, [_printPlanObject] does; as text, the
/// dry-run closing line follows, naming the clean tree the run needs when
/// [isTreeDirty].
void _printDryRun(
  MigrateRequest request,
  String planText,
  PlanInputs inputs,
  PlanLists lists, {
  required bool isTreeDirty,
}) {
  final hashLine = 'plan ${planHashOf(planText, inputs)}\n';
  final shown = '$planText$hashLine';
  if (request.asJson) {
    _printPlanObject(request, shown, lists, isTreeDirty: isTreeDirty);
    return;
  }
  _printPlan(request, shown);
  request.out.writeln(
    isTreeDirty
        ? '$_dryRunLine; the run needs a clean working tree'
        : _dryRunLine,
  );
}

const _dryRunLine = 'dry run: nothing written';

/// The command the closing line tells the reader to run.
const _checkCommand = 'specstone check';
const _migrateCommand = 'specstone migrate';

/// Says [text] after the plan: on [MigrateRequest.out], or under `--json` on
/// its `say`, so the object stays alone on `out`.
void _say(MigrateRequest request, String text, {bool endsLine = true}) {
  if (request.asJson) {
    request.say(text.trimRight());
  } else if (endsLine) {
    request.out.writeln(text);
  } else {
    request.out.write(text);
  }
}

/// Returns the path of each create and write step of [steps], with the real
/// path of `.codex/hooks.json` at [root] and under each of its [tops] shown as
/// that project path.
///
/// A journal holds real paths, so a `.codex` folder or hooks file that is a
/// link inside the project would otherwise hide the file.
List<String> _writtenProjectPathsOf(
  List<JournalStep> steps,
  Directory root,
  List<String> tops,
) {
  final hooksPathOfReal = {
    for (final top in ['', ...tops])
      RunPlan.realPath(_hooksPathAt(top), root): _hooksPathAt(top),
  };
  return [
    for (final step in steps)
      if (step case CreateStep(:final path) || WriteStep(:final path))
        hooksPathOfReal[path] ?? path,
  ];
}

/// Returns the project path of `.codex/hooks.json` under [top], `''` for the
/// root.
String _hooksPathAt(String top) {
  final hooksPath = SpecstoneHookFile.codexHooks.path;
  return top.isEmpty ? hooksPath : '$top/$hooksPath';
}

/// Says the Codex trust line when [writtenPaths] hold `.codex/hooks.json`.
void _printCodexTrustLine(MigrateRequest request, List<String> writtenPaths) {
  if (holdsCodexHooks(writtenPaths)) _say(request, codexTrustLine);
}

/// Says how many findings a whole-project `check` reports at [root] after the
/// last commit, then the `run:` line, and returns the commands it names.
Future<List<String>> _printClosingLine(
  MigrateRequest request,
  Directory root,
) async {
  final findings = await ReadSession.runAsync(
    (session) async => (await runCheck(session)).findings.length,
    templates: request.templates,
    workingDirectory: root,
    homeDirectory: request.homeDirectory,
  );
  _say(request, 'check: $findings findings left');
  _say(request, runLine(_checkCommand));
  return const [_checkCommand];
}

/// Refuses a `--yes` run whose plan is not the one the Owner saw.
///
/// Throws [MigrateFault] `plan_mismatch` when [planText] and [inputs] do not
/// hash to the request's plan hash, or the request carries none.
void _requireSeenPlan(
  MigrateRequest request,
  String planText,
  PlanInputs inputs,
) {
  if (request.planHash == planHashOf(planText, inputs)) return;
  throw MigrateFault(
    MigrateFaultCode.planMismatch,
    'the plan is not the one the Owner saw in the dry run; show the new dry '
    'run to the Owner and ask for a new ok',
    run: [_dryRunCommandOf(request)],
  );
}

/// Returns the command that prints the plan of [request]: `migrate --dry-run`
/// with each `--add` and `--remove` name in the order the request gives.
String _dryRunCommandOf(MigrateRequest request) =>
    _migrateCommandOf(request, dryRun: true);

/// Returns the command the Owner runs at a terminal to apply [request]:
/// `migrate` with each `--add` and `--remove` name, and no `--yes`.
String _applyCommandOf(MigrateRequest request) =>
    _migrateCommandOf(request, dryRun: false);

String _migrateCommandOf(MigrateRequest request, {required bool dryRun}) =>
    specstoneCommand([
      'migrate',
      if (dryRun) '--dry-run',
      for (final name in request.addedPacks) ...['--add', name],
      for (final name in request.removedPacks) ...['--remove', name],
    ]);

/// Returns the journal target of the migrate run at [root].
///
/// A run passes its plan's `AgentWritePlan.writeSet` as [agentFiles], which
/// the journal record keeps, so a replay admits them.
JournalTarget _targetOf(
  Directory root,
  MigrateRequest request,
  RootTrust trust, {
  Set<String>? agentFiles,
}) => JournalTarget(
  projectRoot: root,
  docsRoot: Directory.fromUri(root.uri.resolve(docsFolderName)),
  homeDirectory: request.homeDirectory,
  trust: trust,
  agentFiles: agentFiles ?? const {},
  runGit: request.runGit,
  warn: (line) => _warn(request, line),
);

/// Prints a `commit <n> <sha>: <subject>` line per commit of the [steps] since
/// the first one's base, where `n` is the step's place in a two-commit run.
///
/// A commit whose message holds no step's message, such as the Owner's own
/// between two runs, is not listed.
void _printCommits(
  MigrateRequest request,
  Directory root,
  List<CommitStep> steps,
) {
  final firstNumber = 3 - steps.length;
  final commits = commitsSince(root, steps.first.base, request.runGit);
  for (final GitCommit(:sha, :subject, :message) in commits) {
    final index = steps.indexWhere((step) => step.carriedBy(message));
    if (index < 0) continue;
    _say(request, 'commit ${firstNumber + index} $sha: $subject');
  }
}
