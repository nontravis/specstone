import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:specstone_core/src/fault.dart';

/// An index query fault code.
///
/// Values follow catalog order. [wire] is the snake_case code printed in the
/// JSON `error.code`; [exitStatus] is the process exit status for the fault.
enum IndexFaultCode {
  argumentMissing('argument_missing', 64),
  argumentConflict('argument_conflict', 64),
  argumentInvalid('argument_invalid', 64),
  docNotFound('doc_not_found', 64),
  sectionNotFound('section_not_found', 64),
  untypedTarget('untyped_target', 64),
  codePathNotFound('code_path_not_found', 64),
  codePathOutsideProject('code_path_outside_project', 64),
  queryTooShort('query_too_short', 64),
  indexNotWritable('index_not_writable', 73),
  indexBusy('index_busy', 75);

  new(this.wire, this.exitStatus);

  /// The snake_case code printed in the JSON envelope.
  final String wire;

  /// The process exit status for the fault.
  final int exitStatus;
}

/// The one fault `get`, `search`, and `context` raise for a failed query.
///
/// [message] is plain text with no location prefix.
final class IndexFault implements SpecstoneFault, RunsCommands {
  new(
    this.code,
    this.message, {
    this.cause,
    this.run = const [],
    this.refusedSuffix,
    this.misses = const [],
  });

  /// The catalog code of this fault.
  final IndexFaultCode code;

  /// Plain human text with no location prefix.
  final String message;

  /// The underlying path and OS error, shown only by [toString].
  final String? cause;

  @override
  final List<String> run;

  /// The `#<section key>` or `@<hash>` a whole-doc write refused, which the
  /// command prints again cut; null for any other fault.
  final String? refusedSuffix;

  /// The names a `doc_not_found` fault found no doc for, in argument order;
  /// empty for any other fault.
  final List<NameMiss> misses;

  /// Whether the reader runs the same command again: an index another call
  /// holds or the reader can make writable.
  @override
  bool get rerun =>
      code == IndexFaultCode.indexBusy ||
      code == IndexFaultCode.indexNotWritable;

  @override
  int get exitStatus => code.exitStatus;

  /// Returns the JSON envelope `{'error': {...}}`.
  @override
  Map<String, Object> toJson() => {
    'error': {'code': code.wire, 'message': message},
  };

  /// Returns [message].
  @override
  String toText() => message;

  @override
  String toString() => switch (cause) {
    final cause? when cause.isNotEmpty => '$message (cause: $cause)',
    _ => message,
  };
}

/// The faults of one call that reads several names and finds two or more
/// faults.
///
/// [faults] holds them in argument order: one per code from `get`, one per
/// name from a several-target read such as `structure`. The exit status and
/// the JSON envelope are the first fault's.
final class IndexFaults implements SpecstoneFault, RunsCommands {
  const new(this.faults);

  /// The faults, in argument order.
  final List<SpecstoneFault> faults;

  /// The commands of the faults that run any, in order, each once.
  @override
  List<String> get run => {
    for (final fault in faults)
      if (fault case RunsCommands(:final run)) ...run,
  }.toList();

  /// Whether the reader runs the same command again: never, since the faults
  /// name different docs.
  @override
  bool get rerun => false;

  @override
  int get exitStatus => faults.first.exitStatus;

  /// Returns the first fault's envelope.
  @override
  Map<String, Object> toJson() => faults.first.toJson();

  /// Returns one line per fault.
  @override
  String toText() => faults.map((fault) => fault.toText()).join('\n');

  @override
  String toString() => toText();
}

/// A name that resolved to no doc, and the commands that name close docs.
///
/// The close docs are read from the index only when [closeAddresses] is
/// first read, so a caller that catches the fault and drops it pays nothing.
final class NameMiss {
  new({
    required this.given,
    required this.fallback,
    required List<String> Function() closeAddresses,
    this.refusesSuffix = false,
  }) : _closeAddresses = closeAddresses;

  /// The name as the reader typed it, its doc type prefix included.
  final String given;

  /// The command that finds the doc when none is close.
  final String fallback;

  /// Whether the command refuses a `#<section key>` or `@<hash>` after the
  /// name, so a line that swaps the name drops it.
  final bool refusesSuffix;

  final List<String> Function() _closeAddresses;
  List<String>? _read;

  /// Whether [closeAddresses] has been read.
  bool get isRead => _read != null;

  /// The addresses of the docs closest to [given], at most 3, closest first.
  List<String> get closeAddresses => _read ??= _closeAddresses();

  /// The `get` command of each close doc, or [fallback] when none is close.
  List<String> get getCommands => [
    for (final address in closeAddresses) specstoneCommand(['get', address]),
    if (closeAddresses.isEmpty) fallback,
  ];
}
