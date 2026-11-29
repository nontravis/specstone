import 'dart:convert';
import 'dart:io';

/// The highest status a POSIX child exits with: `WEXITSTATUS` keeps 8 bits.
const _highestExitStatus = 255;

/// The lowest code a POSIX child killed by a signal reports: `-WTERMSIG`, and
/// no signal is above Linux `SIGRTMAX`, 64; macOS has 31.
const _lowestSignalCode = -64;

/// Runs [executable] like [Process.runSync], and throws [UnreadableExitCode]
/// when the exit code it reports is no status a child can return here.
///
/// The library's synchronous children start here. A garbage code inside the
/// real range still passes, a garbage 0 as success; only the SDK fix below
/// removes that risk.
ProcessResult runProcessSync(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
  bool includeParentEnvironment = true,
  Encoding? stdoutEncoding = systemEncoding,
}) {
  // WORKAROUND: dart-lang/sdk#47889 runSync can return an uninitialized exit code; remove when the Dart SDK that builds the CLI and runs the tests holds 9ed83e8
  // Removal deletes requireExitStatus, UnreadableExitCode, their tests, and
  // this helper's callers go back to Process.runSync.
  final result = Process.runSync(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: environment,
    includeParentEnvironment: includeParentEnvironment,
    stdoutEncoding: stdoutEncoding,
  );
  return requireExitStatus(
    result,
    executable: executable,
    arguments: arguments,
    isWindows: Platform.isWindows,
  );
}

/// Returns [result] when its exit code is one a child can return, which on
/// POSIX is -64 to 255 and on Windows any 32-bit code.
///
/// Throws [UnreadableExitCode] otherwise; the child's real status is then
/// unknown, so the caller must not read success or failure.
ProcessResult requireExitStatus(
  ProcessResult result, {
  required String executable,
  required List<String> arguments,
  required bool isWindows,
}) {
  final code = result.exitCode;
  if (isWindows || (code >= _lowestSignalCode && code <= _highestExitStatus)) {
    return result;
  }
  throw UnreadableExitCode(executable, arguments, code);
}

/// A child that ran but whose exit status the Dart VM did not read
/// (dart-lang/sdk#47889); [errorCode] holds the garbage code it reported.
final class UnreadableExitCode extends ProcessException {
  const new(String executable, List<String> arguments, int code)
    : super(
        executable,
        arguments,
        'exit code $code is no status a child returns; the Dart VM read no '
        'exit status (dart-lang/sdk#47889)',
        code,
      );
}
