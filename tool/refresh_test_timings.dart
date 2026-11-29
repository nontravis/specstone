// Rewrites tool/test_timings.json from the Windows test reports of a CI run.
//
// Usage: dart run tool/refresh_test_timings.dart <run id>
//        dart run tool/refresh_test_timings.dart --dir <folder>
//
// Run from the repo root. `<run id>` downloads the artifacts of that run with
// `gh`; `--dir` reads a folder that already holds them. Each artifact is a
// folder `test-results-windows-latest-<core|cli>-<shard>` holding the JSON
// lines of `dart test --reporter json` as `test-results.json`. A suite seen in
// any artifact gets all its files re-timed; a suite with no artifact keeps its
// old seconds. Prints a count line on stdout, exit 0. Any error prints
// `refresh_test_timings: <message>` on stderr, exit 1, and leaves the timing
// file untouched.
import 'dart:convert';
import 'dart:io';

const String _timingsPath = 'tool/test_timings.json';
const String _reportName = 'test-results.json';
const String _artifactPattern = 'test-results-windows-latest-*';
const List<String> _suites = ['cli', 'core'];
const int _msPerTenthSecond = 100;
const String _usage =
    'usage: dart run tool/refresh_test_timings.dart <run id> | --dir <folder>';

final RegExp _artifactFolder = RegExp(
  r'^test-results-windows-latest-(core|cli)-(\d+)$',
);
final RegExp _runId = RegExp(r'^\d+$');

/// A refused run: printed as `refresh_test_timings: <message>` on stderr.
final class _Failure implements Exception {
  new(this.message);

  final String message;
}

Future<void> main(List<String> arguments) async {
  try {
    final measured = await _measureFrom(arguments);
    final merged = _merge(_readOldTimings(), measured.seconds);
    _writeAtomically(_encode(merged));
    stdout.writeln(
      'refresh_test_timings: ${_summary('core', merged, measured)}, '
      '${_summary('cli', merged, measured)}',
    );
  } on _Failure catch (failure) {
    stderr.writeln('refresh_test_timings: ${failure.message}');
    exitCode = 1;
  } on FileSystemException catch (error) {
    stderr.writeln('refresh_test_timings: ${error.message}: ${error.path}');
    exitCode = 1;
  }
}

/// Writes [text] to a temp file beside the timing file, then renames it over
/// the timing file, so a crash never leaves a half-written file.
void _writeAtomically(String text) {
  final temp = File('$_timingsPath.tmp');
  try {
    temp
      ..writeAsStringSync(text)
      ..renameSync(_timingsPath);
  } finally {
    if (temp.existsSync()) temp.deleteSync();
  }
}

/// Names a suite's file count and the shard indices its artifacts held.
String _summary(
  String suite,
  Map<String, Map<String, Object?>> merged,
  _Measurement measured,
) {
  final shards = measured.shards[suite];
  final seen = shards == null ? 'no artifact' : 'shards ${shards.join(',')}';
  return '$suite ${merged[suite]!.length} files ($seen)';
}

/// Seconds per test file, per suite, and the shard indices seen per suite.
final class _Measurement {
  const new(this.seconds, this.shards);

  final Map<String, Map<String, double>> seconds;
  final Map<String, List<int>> shards;
}

/// Returns the measurement of the artifacts [arguments] name.
Future<_Measurement> _measureFrom(List<String> arguments) async {
  switch (arguments) {
    case ['--dir', final folder]:
      return _measure(Directory(folder));
    case [final runId] when _runId.hasMatch(runId):
      return _measureDownload(runId);
    default:
      throw _Failure(_usage);
  }
}

Future<_Measurement> _measureDownload(String runId) async {
  final folder = await Directory.systemTemp.createTemp('refresh_timings_');
  try {
    await _download(runId, folder);
    return _measure(folder);
  } finally {
    await folder.delete(recursive: true);
  }
}

Future<void> _download(String runId, Directory folder) async {
  final ProcessResult result;
  try {
    result = await Process.run('gh', [
      'run',
      'download',
      runId,
      '--pattern',
      _artifactPattern,
      '--dir',
      folder.path,
    ]);
  } on ProcessException catch (error) {
    throw _Failure('cannot run gh: ${error.message}');
  }
  if (result.exitCode != 0) {
    throw _Failure(
      'gh run download $runId exited ${result.exitCode}: '
      '${(result.stderr as String).trim()}',
    );
  }
}

/// Sums the test durations of every report under [folder] into seconds per
/// file, per suite.
_Measurement _measure(Directory folder) {
  final milliseconds = <String, Map<String, int>>{};
  final shards = <String, List<int>>{};
  final artifacts = folder.listSync().whereType<Directory>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final artifact in artifacts) {
    final name = artifact.path.split(RegExp(r'[\\/]')).last;
    final match = _artifactFolder.firstMatch(name);
    if (match == null) continue;
    final suite = match[1]!;
    shards.putIfAbsent(suite, () => []).add(int.parse(match[2]!));
    final files = milliseconds.putIfAbsent(suite, () => {});
    _ReportReader(files).read(File('${artifact.path}/$_reportName'));
  }
  if (milliseconds.isEmpty) {
    throw _Failure('no $_artifactPattern folder in ${folder.path}');
  }
  final seconds = {
    for (final MapEntry(:key, :value) in milliseconds.entries)
      key: {
        for (final MapEntry(key: file, value: ms) in value.entries)
          file: (ms / _msPerTenthSecond).round() / 10,
      },
  };
  return _Measurement(seconds, {
    for (final MapEntry(:key, :value) in shards.entries) key: value..sort(),
  });
}

/// Adds the test durations of one JSON-lines report to a suite's totals.
final class _ReportReader {
  new(this._millisecondsByFile);

  final Map<String, int> _millisecondsByFile;
  final Map<int, String> _suitePaths = {};
  final Map<int, int> _testSuites = {};
  final Map<int, int> _testStarts = {};

  void read(File report) {
    for (final line in report.readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      try {
        _accept(jsonDecode(line));
      } on FormatException catch (error) {
        throw _Failure('malformed report ${report.path}: ${error.message}');
      }
    }
  }

  void _accept(Object? event) {
    switch (event) {
      case {
        'type': 'suite',
        'suite': {'id': final int id, 'path': final String path},
      }:
        _suitePaths[id] = path.replaceAll(r'\', '/');
      case {
        'type': 'testStart',
        'time': final int time,
        'test': {'id': final int id, 'suiteID': final int suiteId},
      }:
        _testSuites[id] = suiteId;
        _testStarts[id] = time;
      case {'type': 'testDone', 'testID': final int id, 'time': final int time}:
        _finish(id, time);
    }
  }

  void _finish(int testId, int time) {
    final path = _suitePaths[_testSuites[testId]];
    final start = _testStarts[testId];
    if (path == null || start == null) return;
    _millisecondsByFile[path] = (_millisecondsByFile[path] ?? 0) + time - start;
  }
}

Map<String, Object?> _readOldTimings() {
  final file = File(_timingsPath);
  if (!file.existsSync()) throw _Failure('missing timing file: $_timingsPath');
  try {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is Map<String, Object?>) return decoded;
    throw _Failure('timing file $_timingsPath is not an object');
  } on FormatException catch (error) {
    throw _Failure('malformed timing file $_timingsPath: ${error.message}');
  }
}

/// Takes each suite from [measured] when present, else from [old].
Map<String, Map<String, Object?>> _merge(
  Map<String, Object?> old,
  Map<String, Map<String, double>> measured,
) {
  return {
    for (final suite in _suites)
      suite: _sorted(
        measured[suite] ??
            switch (old[suite]) {
              final Map<String, Object?> kept => kept,
              _ => throw _Failure(
                'timing file $_timingsPath has no "$suite" object',
              ),
            },
      ),
  };
}

Map<String, Object?> _sorted(Map<String, Object?> map) => {
  for (final key in map.keys.toList()..sort()) key: map[key],
};

String _encode(Map<String, Map<String, Object?>> timings) =>
    '${const JsonEncoder.withIndent('  ').convert(timings)}\n';
