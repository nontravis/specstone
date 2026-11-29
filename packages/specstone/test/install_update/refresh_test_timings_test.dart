@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../helpers/script_sandbox.dart';
import '../helpers/temp_tree.dart';

const _timingsPath = 'tool/test_timings.json';
const _artifactPrefix = 'test-results-windows-latest';
const _reportName = 'test-results.json';

late File _tool;

/// One run of the tool: its exit code and both streams.
final class _Run {
  const new(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;
}

/// A test's start and end, in milliseconds since the run began.
final class _Span {
  const new(this.start, this.end);

  final int start;
  final int end;
}

/// Builds the JSON lines of a report; keys are `\`-separated suite paths.
String _report(Map<String, List<_Span>> spansBySuite) {
  final events = <Map<String, Object?>>[];
  var id = 0;
  for (final MapEntry(:key, :value) in spansBySuite.entries) {
    final suiteId = id++;
    events.add({
      'type': 'suite',
      'time': 0,
      'suite': {'id': suiteId, 'platform': 'vm', 'path': key},
    });
    for (final (index, span) in value.indexed) {
      final testId = id++;
      events
        ..add({
          'type': 'testStart',
          'time': span.start,
          'test': {
            'id': testId,
            'name': index == 0 ? 'loading $key' : 'test $index',
            'suiteID': suiteId,
          },
        })
        ..add({
          'type': 'testDone',
          'time': span.end,
          'testID': testId,
          'result': 'success',
          'hidden': index == 0,
        });
    }
  }
  return '${events.map(jsonEncode).join('\n')}\n';
}

String _timings(Map<String, Map<String, num>> suites) =>
    '${const JsonEncoder.withIndent('  ').convert(suites)}\n';

Map<String, Object?> _readTimings(Directory root) =>
    jsonDecode(File('${root.path}/$_timingsPath').readAsStringSync())
        as Map<String, Object?>;

Future<_Run> _runTool(
  Directory root,
  List<String> args, {
  Map<String, String>? environment,
}) async {
  final result = await Process.run(
    Platform.resolvedExecutable,
    [_tool.path, ...args],
    workingDirectory: root.path,
    environment: environment,
  );
  return _Run(
    result.exitCode,
    result.stdout as String,
    result.stderr as String,
  );
}

/// A `gh` script body that stands for "no gh on PATH": nothing is installed.
const _missingGh = '';

/// Returns a PATH with a stub `gh` running [script], or only an empty folder
/// when [script] is [_missingGh]; null for a run that needs no gh.
Future<Map<String, String>?> _ghEnvironment(String? script) async {
  if (script == null) return null;
  final stubs = await Directory.systemTemp.createTemp('gh_stub_');
  addTearDown(() => stubs.delete(recursive: true));
  if (script == _missingGh) return {'PATH': stubs.path};
  final gh = File('${stubs.path}/gh')..writeAsStringSync(script);
  await Process.run('chmod', ['+x', gh.path]);
  return {'PATH': '${stubs.path}:${Platform.environment['PATH']}'};
}

Future<Directory> _fixture({
  String oldTimings = '{"cli": {}, "core": {}}\n',
  Map<String, String> artifacts = const {},
}) => writeTree({
  _timingsPath: oldTimings,
  for (final MapEntry(:key, :value) in artifacts.entries)
    'artifacts/$_artifactPrefix-$key/$_reportName': value,
});

void main() {
  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('refresh_timings_');
    addTearDown(() => folder.delete(recursive: true));
    _tool = File('${folder.path}/refresh_test_timings.dill');
    final compile = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'tool/refresh_test_timings.dart',
      '-o',
      _tool.path,
    ], workingDirectory: repoRoot().path);
    if (compile.exitCode != 0) {
      throw StateError(
        'compiling the refresh tool exited ${compile.exitCode}: '
        '${compile.stderr}',
      );
    }
  });

  test(
    'a file weighs the sum of its test durations, loading included',
    () async {
      final root = await _fixture(
        artifacts: {
          'core-0': _report({
            r'test\src\a_test.dart': [
              const _Span(0, 1500),
              const _Span(1500, 4000),
              const _Span(4000, 4200),
            ],
          }),
        },
      );
      final run = await _runTool(root, ['--dir', '${root.path}/artifacts']);
      expect(run.exitCode, 0, reason: run.stderr);
      expect(
        run.stdout.trim(),
        'refresh_test_timings: core 1 files (shards 0), '
        'cli 0 files (no artifact)',
      );
      expect(_readTimings(root)['core'], {'test/src/a_test.dart': 4.2});
    },
  );

  test('each suite takes the seconds of its own artifacts', () async {
    final root = await _fixture(
      oldTimings: _timings({
        'cli': {'test/stale_test.dart': 9, 'test/y_test.dart': 9},
        'core': {'test/stale_test.dart': 9},
      }),
      artifacts: {
        'core-0': _report({
          r'test\a_test.dart': [const _Span(0, 1000)],
        }),
        'core-1': _report({
          r'test\b_test.dart': [const _Span(0, 2000)],
        }),
        'cli-1': _report({
          r'test\c_test.dart': [const _Span(0, 3000)],
        }),
      },
    );
    final run = await _runTool(root, ['--dir', '${root.path}/artifacts']);
    expect(run.exitCode, 0, reason: run.stderr);
    expect(
      run.stdout.trim(),
      'refresh_test_timings: core 2 files (shards 0,1), '
      'cli 1 files (shards 1)',
    );
    expect(_readTimings(root), {
      'cli': {'test/c_test.dart': 3.0},
      'core': {'test/a_test.dart': 1.0, 'test/b_test.dart': 2.0},
    });
  });

  test('a suite with no artifact keeps its old seconds', () async {
    final root = await _fixture(
      oldTimings: _timings({
        'cli': {'test/x_test.dart': 7.0},
        'core': {'test/stale_test.dart': 9},
      }),
      artifacts: {
        'core-0': _report({
          r'test\a_test.dart': [const _Span(0, 1000)],
        }),
      },
    );
    final run = await _runTool(root, ['--dir', '${root.path}/artifacts']);
    expect(run.exitCode, 0, reason: run.stderr);
    expect(_readTimings(root), {
      'cli': {'test/x_test.dart': 7.0},
      'core': {'test/a_test.dart': 1.0},
    });
  });

  test(
    'the file is written sorted with a two-space indent and a final newline',
    () async {
      final root = await _fixture(
        artifacts: {
          'core-0': _report({
            r'test\b_test.dart': [const _Span(0, 2000)],
            r'test\a_test.dart': [const _Span(0, 1000)],
          }),
        },
      );
      final run = await _runTool(root, ['--dir', '${root.path}/artifacts']);
      expect(run.exitCode, 0, reason: run.stderr);
      expect(
        File('${root.path}/$_timingsPath').readAsStringSync(),
        '{\n'
        '  "cli": {},\n'
        '  "core": {\n'
        '    "test/a_test.dart": 1.0,\n'
        '    "test/b_test.dart": 2.0\n'
        '  }\n'
        '}\n',
      );
      expect(File('${root.path}/$_timingsPath.tmp').existsSync(), isFalse);
    },
  );

  group(
    'no matching artifact folder exits 1 and leaves the file as it was',
    () {
      const old = '{"cli": {"test/x_test.dart": 7.0}, "core": {}}\n';
      final cases = <String, Map<String, String>>{
        'an empty folder': {},
        'a folder named other-artifact': {
          'other-artifact-core-0': 'not a report',
        },
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        test(key, () async {
          final root = await writeTree({_timingsPath: old});
          await Directory('${root.path}/artifacts').create();
          for (final MapEntry(key: name, value: body) in value.entries) {
            final report = File('${root.path}/artifacts/$name/$_reportName');
            await report.parent.create();
            await report.writeAsString(body);
          }
          final run = await _runTool(root, ['--dir', '${root.path}/artifacts']);
          expect(run.exitCode, 1);
          expect(run.stderr, startsWith('refresh_test_timings: '));
          expect(File('${root.path}/$_timingsPath').readAsStringSync(), old);
        });
      }
    },
  );

  test('a run id downloads the Windows reports with gh', () async {
    final root = await _fixture();
    final stubs = await Directory.systemTemp.createTemp('gh_stub_');
    addTearDown(() => stubs.delete(recursive: true));
    final fixture = File('${stubs.path}/report.json')
      ..writeAsStringSync(
        _report({
          r'test\a_test.dart': [const _Span(0, 1000)],
        }),
      );
    final log = File('${stubs.path}/gh.log');
    final gh = File('${stubs.path}/gh')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'echo "\$@" > "${log.path}"\n'
        'while [ \$# -gt 0 ]; do\n'
        '  [ "\$1" = "--dir" ] && dir="\$2"\n'
        '  shift\n'
        'done\n'
        'mkdir -p "\$dir/$_artifactPrefix-core-0"\n'
        'cp "${fixture.path}" "\$dir/$_artifactPrefix-core-0/$_reportName"\n',
      );
    await Process.run('chmod', ['+x', gh.path]);
    final run = await _runTool(
      root,
      ['123'],
      environment: {'PATH': '${stubs.path}:${Platform.environment['PATH']}'},
    );
    expect(run.exitCode, 0, reason: run.stderr);
    expect(
      log.readAsStringSync(),
      startsWith('run download 123 --pattern $_artifactPrefix-* --dir '),
    );
    expect(_readTimings(root)['core'], {'test/a_test.dart': 1.0});
  }, testOn: '!windows');

  group('a bad run exits 1 with a message and leaves the file as it was', () {
    const old = '{"cli": {"test/x_test.dart": 7.0}, "core": {}}\n';
    final goodReport = _report({
      r'test\a_test.dart': [const _Span(0, 1000)],
    });
    final cases =
        <
          String,
          ({
            String timings,
            Map<String, String?> reports,
            List<String>? args,
            String? gh,
          })
        >{
          'no argument': (timings: old, reports: {}, args: [], gh: null),
          'a run id that is not a number': (
            timings: old,
            reports: {},
            args: ['abc'],
            gh: null,
          ),
          'gh exits non-zero': (
            timings: old,
            reports: {},
            args: ['123'],
            gh: '#!/bin/sh\necho boom >&2\nexit 3\n',
          ),
          'gh is not on PATH': (
            timings: old,
            reports: {},
            args: ['123'],
            gh: _missingGh,
          ),
          'a report line that is not JSON': (
            timings: old,
            reports: {'core-0': 'not json\n'},
            args: null,
            gh: null,
          ),
          'a matching folder with no report': (
            timings: old,
            reports: {'core-0': null},
            args: null,
            gh: null,
          ),
          'a malformed timing file': (
            timings: '{',
            reports: {'core-0': goodReport},
            args: null,
            gh: null,
          ),
          'a timing file lacking a suite that has no artifact': (
            timings: '{"cli": {}}\n',
            reports: {'cli-0': goodReport},
            args: null,
            gh: null,
          ),
        };
    for (final MapEntry(:key, :value) in cases.entries) {
      test(key, () async {
        final root = await writeTree({_timingsPath: value.timings});
        for (final MapEntry(key: name, value: body) in value.reports.entries) {
          final folder = Directory(
            '${root.path}/artifacts/$_artifactPrefix-$name',
          );
          await folder.create(recursive: true);
          if (body != null) {
            await File('${folder.path}/$_reportName').writeAsString(body);
          }
        }
        final run = await _runTool(
          root,
          value.args ?? ['--dir', '${root.path}/artifacts'],
          environment: await _ghEnvironment(value.gh),
        );
        expect(run.exitCode, 1);
        expect(run.stderr, startsWith('refresh_test_timings: '));
        expect(
          File('${root.path}/$_timingsPath').readAsStringSync(),
          value.timings,
        );
      }, testOn: value.gh == null ? null : '!windows');
    }
  });
}
