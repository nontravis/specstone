/// A failure the CLI reports as an error envelope and a process exit status.
///
/// Every fault in the core package implements this, so the command runner
/// prints and exits on one shape.
abstract interface class SpecstoneFault implements Exception {
  /// The process exit status for this fault.
  int get exitStatus;

  /// Returns the JSON envelope `{'error': {...}}` printed under `--json`.
  Map<String, Object> toJson();

  /// Returns the stderr form `<file>[:<line>][: <key>]: <message>`.
  String toText();
}

/// A fault whose message tells the reader to run commands.
///
/// The CLI prints [run] after the fault's text, one `run:` line per command,
/// and under `--json` in the error object's `run` array; the fault's own
/// text and JSON never hold them.
abstract interface class RunsCommands {
  /// The commands to run, each with its real values.
  List<String> get run;

  /// Whether the reader runs the refused command again once [run] is done.
  bool get rerun;
}
