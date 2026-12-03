import 'package:specstone_core/src/fault.dart';

/// A setup and migration fault code.
///
/// [wire] is the snake_case code printed in the error envelope; [exitStatus]
/// is the process exit status for the fault.
enum MigrateFaultCode {
  workingTreeDirty('working_tree_dirty', 75),
  gitWorkTreeRequired('git_work_tree_required', 78),
  upgradeCollision('upgrade_collision', 65),
  overrideDangling('override_dangling', 78),
  configExists('config_exists', 64),
  gitFailed('git_failed', 75),
  planMismatch('plan_mismatch', 75),
  agentBlockMalformed('agent_block_malformed', 65),
  agentFilesNewer('agent_files_newer', 78);

  new(this.wire, this.exitStatus);

  /// The snake_case code printed in the error envelope.
  final String wire;

  /// The process exit status for the fault.
  final int exitStatus;
}

/// A refusal of `migrate --add` that the CLI prints as a usage error.
///
/// It carries no wire code: the run stops with exit status 64 and [message].
final class MigrateUsageError implements Exception {
  new(this.message);

  /// Plain human text with no location prefix.
  final String message;

  @override
  String toString() => 'MigrateUsageError: $message';
}

/// The one fault `specstone migrate` and `specstone setup` raise for a refused
/// run.
///
/// [message] is plain text with no location prefix; the commands it asks the
/// reader to run ride in [run] and [rerun], never in the message.
final class MigrateFault implements SpecstoneFault, RunsCommands {
  new(
    this.code,
    this.message, {
    this.file,
    this.line,
    this.key,
    this.relatedFiles = const [],
    this.more = const [],
    this.run = const [],
    this.rerun = false,
  });

  /// The catalog code of this fault.
  final MigrateFaultCode code;

  /// Plain human text with no location prefix.
  final String message;

  /// The path the fault concerns, relative to the project root.
  final String? file;

  /// The 1-based line in [file] the fault concerns, when one applies.
  final int? line;

  /// The key the fault concerns inside [file], when one applies.
  final String? key;

  /// The other paths involved.
  final List<String> relatedFiles;

  /// The further entries of the same fault, such as every dangling override.
  final List<MigrateFault> more;

  /// The commands the reader runs after the fix, none by default.
  @override
  final List<String> run;

  /// Whether the reader runs the refused command again once the fix is done.
  @override
  final bool rerun;

  /// Returns this fault with [message] and [more] replaced when given, every
  /// other field kept.
  MigrateFault copyWith({String? message, List<MigrateFault>? more}) =>
      MigrateFault(
        code,
        message ?? this.message,
        file: file,
        line: line,
        key: key,
        relatedFiles: relatedFiles,
        more: more ?? this.more,
        run: run,
        rerun: rerun,
      );

  @override
  int get exitStatus => code.exitStatus;

  /// Returns the JSON envelope `{'error': {...}}` of this entry; [more] is
  /// not part of it.
  ///
  /// `file`, `line`, and `key` appear when set; `relatedFiles` appears when
  /// not empty.
  @override
  Map<String, Object> toJson() => {
    'error': {
      'code': code.wire,
      'message': message,
      'file': ?file,
      'line': ?line,
      'key': ?key,
      if (relatedFiles.isNotEmpty) 'relatedFiles': relatedFiles,
    },
  };

  /// Returns this entry's line, then each of [more] on its own line.
  ///
  /// An entry reads [message] alone without a file, else
  /// `<file>[:<line>][: <key>]: <message>[; also <f1>, <f2>]`.
  @override
  String toText() =>
      [_entryText(), for (final next in more) next.toText()].join('\n');

  String _entryText() {
    final file = this.file;
    if (file == null) return message;
    final place = line == null ? file : '$file:$line';
    final located = key == null ? '$place: $message' : '$place: $key: $message';
    return relatedFiles.isEmpty
        ? located
        : '$located; also ${relatedFiles.join(', ')}';
  }

  @override
  String toString() => 'MigrateFault(${code.wire}): ${toText()}';
}
