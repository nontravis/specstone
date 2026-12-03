import 'dart:convert';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:specstone/src/command_runner.dart';
import 'package:specstone_core/specstone_core.dart';

const _rerunStdinNote = '; the rerun needs the same stdin';

/// The hidden flag a bare `--out` is read as; see `withBareOut`.
const bareOutFlag = 'bare-out';

/// The options no bare `--out` file name lists as a flag.
const Set<String> _notOutFlags = {'out', 'json', 'target', bareOutFlag};

/// The faults that refuse a command on a pack pin, so no stale-files line
/// follows them.
const Set<FaultCode> _pinRefusals = {
  FaultCode.packPinBelowFloor,
  FaultCode.packPinNewer,
  FaultCode.packPinOlder,
};

/// Base class of every Specstone command.
///
/// Sends usage to the runner's `out` sink; `Command.printUsage` writes to the
/// process stdout, which bypasses the injected sink. The cast means a
/// [SpecstoneCommand] runs only under a [SpecstoneCommandRunner], never under
/// another `CommandRunner`.
abstract class SpecstoneCommand extends Command<int> {
  /// Encoder for every JSON object a command prints, two-space indented.
  static const JsonEncoder pretty = JsonEncoder.withIndent('  ');

  /// The [SpecstoneCommandRunner] this command runs under.
  SpecstoneCommandRunner get specstoneRunner =>
      runner! as SpecstoneCommandRunner;

  @override
  void printUsage() => specstoneRunner.out.writeln(usage);

  /// Adds the shared `--target` option a command that resolves a doc address
  /// takes: the code target its names stay in.
  void addTargetOption() {
    argParser.addOption(
      'target',
      help: "Keep names to one code target's docs and the shared docs.",
    );
  }

  /// Adds the shared `--out` option a command that can save its output to a
  /// file takes, and the hidden flag `withBareOut` turns a bare `--out` into.
  void addOutOption() {
    argParser
      ..addOption(
        'out',
        valueHelp: 'path',
        help:
            'Write the output to this file, or under .specstone/ when given '
            'no path, and print its header.',
      )
      ..addFlag(bareOutFlag, negatable: false, hide: true);
  }

  /// Whether [args] carry `--out`, with a path or bare.
  bool writesOut(ArgResults args) =>
      args.option('out') != null || args.flag(bareOutFlag);

  /// Throws through `usageException` when [args] name a refused combination.
  ///
  /// The runner calls it before it resolves any `--out` path, so a refusal is
  /// the same with or without `--out`.
  void refuseArgs(ArgResults args) {}

  /// Whether the run [args] name prints a reply `--out` may save.
  ///
  /// A command whose parser declares `dry-run` prints a reply only under it;
  /// another command overrides this and [outRefusal] when it has such a run.
  bool isReplyRun(ArgResults args) =>
      !argParser.options.containsKey('dry-run') || args.flag('dry-run');

  /// The `argument_invalid` message for an `--out` in a run that is no reply
  /// run.
  String get outRefusal => '--out goes with --dry-run';

  /// Whether the command writes its own `--out` files, which the runner then
  /// leaves alone.
  bool get writesOwnOut => false;

  /// Returns the long names of the options and flags [args] passed but `out`,
  /// `json`, `target`, and the bare-out flag, in code point order.
  List<String> outFlagsOf(ArgResults args) => [
    for (final name in argParser.options.keys)
      if (!_notOutFlags.contains(name) && args.wasParsed(name)) name,
  ]..sort();

  /// Returns the path `--out` names, or null when it is off or bare.
  ///
  /// Throws `argument_invalid` for an empty path, so an empty shell variable
  /// never falls back to the command's own file name.
  String? outPathOf(ArgResults args) {
    final out = args.option('out');
    if (out != null && out.isEmpty) {
      throw IndexFault(
        IndexFaultCode.argumentInvalid,
        '--out takes a file path, not ""',
      );
    }
    return out;
  }

  /// Returns the code target `--target` names, or null when the flag is off.
  ///
  /// A `--target` given no value reads as `''`, which the index refuses as
  /// `argument_missing` (the runner supplies the empty value).
  String? targetOf(ArgResults args) => args.option('target');

  /// Writes [fault] to `err`, marks the run faulted so no `--out` file is
  /// written, and returns its exit status.
  ///
  /// Prints the JSON envelope when [asJson], else the text form. [warnings]
  /// the run collected before it failed are not lost: the text form prints
  /// them first, and the envelope always carries them as a top-level
  /// `warnings` array beside `error`, empty when the run raised none. The
  /// commands of a [RunsCommands] fault follow the text as `run:` lines, and
  /// the envelope holds them in the `error` object's `run` array.
  int fail(
    SpecstoneFault fault, {
    required bool asJson,
    List<String> warnings = const [],
  }) {
    specstoneRunner.recordFault();
    if (fault is TemplateFault && _pinRefusals.contains(fault.code)) {
      specstoneRunner.recordPinRefusal();
    }
    final commands = _commandsOf(fault);
    final stdinNote = _asksRerunWithStdin(fault) ? _rerunStdinNote : '';
    if (asJson) {
      specstoneRunner.err.writeln(
        pretty.convert({
          ..._withRun(_withNote(fault.toJson(), stdinNote), commands),
          'warnings': warnings,
        }),
      );
    } else {
      warn(warnings);
      specstoneRunner.err.writeln('${fault.toText()}$stdinNote');
      for (final command in commands) {
        specstoneRunner.err.writeln(runLine(command));
      }
    }
    return fault.exitStatus;
  }

  /// Returns the commands [fault] asks the reader to run, the command as the
  /// reader gave it last when the fault asks for a rerun, then the command on
  /// the whole doc for a refused suffix, then one command per close doc of
  /// each name no doc carries.
  ///
  /// A fault of [IndexFaults] gives each member's commands in order, each
  /// once.
  List<String> _commandsOf(SpecstoneFault fault) => switch (fault) {
    IndexFaults(:final faults) => {
      for (final member in faults)
        if (member case RunsCommands(:final run)) ...[
          ...run,
          ..._closeCommandsOf(member),
        ],
    }.toList(),
    RunsCommands(:final run, :final rerun) => [
      ...run,
      if (rerun) commandAsGiven(),
      ..._closeCommandsOf(fault),
    ],
    _ => const [],
  };

  /// Returns the command on the whole doc of a refused suffix, then, for each
  /// name no doc carries, the command as given with that name swapped for the
  /// address of each close doc, else the command that finds one.
  Iterable<String> _closeCommandsOf(SpecstoneFault fault) sync* {
    if (fault is! IndexFault) return;
    if (fault.refusedSuffix case final suffix?) {
      yield commandAsGiven(cutSuffix: suffix);
    }
    for (final miss in fault.misses) {
      final addresses = miss.closeAddresses;
      if (addresses.isEmpty) {
        yield miss.fallback;
      }
      for (final address in addresses) {
        yield commandWithName(
              miss.given,
              address,
              dropsSuffix: miss.refusesSuffix,
            ) ??
            specstoneCommand(['get', address]);
      }
    }
  }

  /// Whether [fault] asks the reader to run this command again and the
  /// command reads stdin.
  bool _asksRerunWithStdin(SpecstoneFault fault) =>
      readsStdin &&
      switch (fault) {
        RunsCommands(:final rerun) => rerun,
        _ => false,
      };

  /// Returns [envelope] with [note] ended onto the `error` message.
  Map<String, Object> _withNote(Map<String, Object> envelope, String note) =>
      switch (envelope['error']) {
        final Map<String, Object?> error
            when note.isNotEmpty && error['message'] is String =>
          {
            ...envelope,
            'error': {...error, 'message': '${error['message']}$note'},
          },
        _ => envelope,
      };

  /// Whether the command reads its input from stdin, so a rerun needs the
  /// same stdin.
  bool get readsStdin => false;

  /// Returns [envelope] with [commands] as the `error` object's `run` array,
  /// or as it is when [commands] is empty.
  Map<String, Object> _withRun(
    Map<String, Object> envelope,
    List<String> commands,
  ) => switch (envelope['error']) {
    final Map<String, Object?> error when commands.isNotEmpty => {
      ...envelope,
      'error': {...error, 'run': commands},
    },
    _ => envelope,
  };

  /// Returns `specstone <command> <arguments>` as the reader typed it.
  ///
  /// [without] names options to leave out, each with its value; [cutSuffix]
  /// is cut from the first argument, or `--opt=value`, that ends with it;
  /// [added] words end the line.
  String commandAsGiven({
    Set<String> without = const {},
    String? cutSuffix,
    List<String> added = const [],
  }) {
    var cut = cutSuffix == null;
    String cutOnce(String argument) {
      if (cut || !argument.endsWith(cutSuffix!)) return argument;
      cut = true;
      return argument.substring(0, argument.length - cutSuffix.length);
    }

    return [
      'specstone',
      for (final command in _pathOf(this)) command.name,
      for (final argument in _argumentsKept(without))
        shellWord(cutOnce(argument)),
      for (final word in added) shellWord(word),
    ].join(' ');
  }

  /// Returns the command as the reader gave it, with the first argument, or
  /// `--opt=value`, that is [given] or starts with [given] and then `#` or `@`
  /// carrying [address] in its place, its `#` or `@` suffix cut when
  /// [dropsSuffix]; null when no argument holds [given].
  String? commandWithName(
    String given,
    String address, {
    bool dropsSuffix = false,
  }) {
    var swapped = false;
    String swapOnce(String argument) {
      final equals = argument.startsWith('--') ? argument.indexOf('=') : -1;
      final lead = equals < 0 ? '' : argument.substring(0, equals + 1);
      final value = argument.substring(lead.length);
      final holdsGiven =
          value == given ||
          value.startsWith('$given#') ||
          value.startsWith('$given@');
      if (swapped || !holdsGiven) return argument;
      swapped = true;
      return '$lead$address${dropsSuffix ? '' : value.substring(given.length)}';
    }

    final words = [
      'specstone',
      for (final command in _pathOf(this)) command.name,
      for (final argument in _argumentsKept(const {}))
        shellWord(swapOnce(argument)),
    ];
    return swapped ? words.join(' ') : null;
  }

  Iterable<String> _argumentsKept(Set<String> without) sync* {
    final given = argResults?.arguments ?? const <String>[];
    var skipsValue = false;
    for (final read in given) {
      if (skipsValue) {
        skipsValue = false;
        continue;
      }
      final argument = read == '--$bareOutFlag' ? '--out' : read;
      final name = argument.startsWith('--') ? argument.split('=').first : null;
      if (name == null || !without.contains(name)) {
        yield argument;
      } else if (!argument.contains('=') &&
          argParser.options[name.substring(2)]?.isFlag == false) {
        skipsValue = true;
      }
    }
  }

  static List<Command<int>> _pathOf(Command<int> command) => [
    if (command.parent case final Command<int> parent) ..._pathOf(parent),
    command,
  ];

  /// Refuses, as a usage error, `--yes` with `--dry-run` or without `--plan`,
  /// and `--plan` without `--yes`.
  ///
  /// The `--yes` refusal ends with the `run:` line of this command as given,
  /// less `--yes`, with `--dry-run` added.
  void checkPlanFlags({
    required bool yes,
    required String? planHash,
    bool dryRun = false,
  }) {
    if (dryRun && yes) usageException('--yes cannot go with --dry-run.');
    if (yes && planHash == null) {
      final dryRunCommand = commandAsGiven(
        without: const {'--yes'},
        added: const ['--dry-run'],
      );
      usageException(
        '--yes needs --plan <hash>, the plan line of the dry run.\n'
        '${runLine(dryRunCommand)}',
      );
    }
    if (!yes && planHash != null) {
      usageException('--plan goes only with --yes.');
    }
  }

  /// Writes each of [warnings] to `err` as `⚠️ WARNING: <warning>`.
  void warn(Iterable<String> warnings) {
    for (final warning in warnings) {
      specstoneRunner.err.writeln('⚠️ WARNING: $warning');
    }
  }

  /// Opens a read session, prints what [answer] returns, and returns its exit
  /// status.
  ///
  /// Prints through [printAnswer] with the session's warnings. A
  /// [SpecstoneFault] from opening the session or from [answer] goes to
  /// [fail] with the warnings collected so far. [fillSearchRows] opens the
  /// session with its search rows filled. [ReadSession.run] closes each
  /// session once and rebuilds an index [answer] finds damaged.
  Future<int> runRead(
    ReadAnswer Function(ReadSession session) answer, {
    required bool asJson,
    bool fillSearchRows = false,
  }) async {
    final runner = specstoneRunner;
    var sessionWarnings = const <String>[];
    final ReadAnswer read;
    try {
      read = ReadSession.run(
        (session) {
          sessionWarnings = session.warnings;
          return answer(session);
        },
        templates: runner.templates,
        workingDirectory: runner.workingDirectory,
        homeDirectory: runner.homeDirectory,
        busyTimeout: runner.busyTimeout,
        fillSearchRows: fillSearchRows,
      );
    } on SpecstoneFault catch (fault) {
      return fail(fault, asJson: asJson, warnings: sessionWarnings);
    }
    return printAnswer(read, sessionWarnings, asJson: asJson);
  }

  /// Returns the object `--json` prints for [answer]: [ReadAnswer.json] with a
  /// `warnings` array of [warnings] then the answer's.
  Map<String, Object?> printedJson(ReadAnswer answer, List<String> warnings) =>
      {
        ...answer.json,
        'warnings': [...warnings, ...answer.warnings],
      };

  /// Prints [answer] and returns its exit status.
  ///
  /// Under [asJson] it prints [printedJson] on `out`. Else it warns on `err`
  /// and writes [ReadAnswer.text] on `out`.
  int printAnswer(
    ReadAnswer answer,
    List<String> warnings, {
    required bool asJson,
  }) {
    final out = specstoneRunner.out;
    if (asJson) {
      out.write('${pretty.convert(printedJson(answer, warnings))}\n');
    } else {
      warn([...warnings, ...answer.warnings]);
      out.write(answer.text);
    }
    return answer.exitStatus;
  }
}
