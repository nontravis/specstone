@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../helpers/script_sandbox.dart';
import '../helpers/temp_tree.dart';

const _corePrefix = 'packages/specstone_core';
const _cliPrefix = 'packages/specstone';
const _timingsPath = 'tool/test_timings.json';

late File _tool;

/// One run of the tool: its exit code and both streams.
final class _Run {
  const new(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;

  List<String> get lines =>
      const LineSplitter().convert(stdout).where((l) => l.isNotEmpty).toList();
}

Future<_Run> _runTool(Directory root, List<String> args) async {
  final result = await Process.run(Platform.resolvedExecutable, [
    _tool.path,
    ...args,
  ], workingDirectory: root.path);
  return _Run(
    result.exitCode,
    result.stdout as String,
    result.stderr as String,
  );
}

String _timings(Map<String, Map<String, num>> suites) =>
    '${const JsonEncoder.withIndent('  ').convert(suites)}\n';

Future<Directory> _fixture({
  required String timings,
  required String prefix,
  required List<String> files,
}) => writeTree({
  _timingsPath: timings,
  for (final file in files) '$prefix/$file': '',
});

Future<List<String>> _shard(
  Directory root,
  String suite,
  int count,
  int index, {
  List<String> flags = const [],
}) async {
  final run = await _runTool(root, [suite, '$count', '$index', ...flags]);
  expect(run.exitCode, 0, reason: run.stderr);
  return run.lines;
}

List<String> _testFilesUnder(String packagePath) {
  final testFolder = Directory('${repoRoot().path}/$packagePath/test');
  final prefix = '${testFolder.parent.path}${Platform.pathSeparator}';
  return [
    for (final entity in testFolder.listSync(recursive: true))
      if (entity is File && entity.path.endsWith('_test.dart'))
        entity.path.substring(prefix.length).replaceAll(r'\', '/'),
  ]..sort();
}

void main() {
  setUpAll(() async {
    final folder = await Directory.systemTemp.createTemp('test_shard_tool_');
    addTearDown(() => folder.delete(recursive: true));
    _tool = File('${folder.path}/test_shard.dill');
    final compile = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'tool/test_shard.dart',
      '-o',
      _tool.path,
    ], workingDirectory: repoRoot().path);
    if (compile.exitCode != 0) {
      throw StateError(
        'compiling the shard tool exited ${compile.exitCode}: '
        '${compile.stderr}',
      );
    }
  });

  test('the longest file goes first into the lightest shard', () async {
    final root = await _fixture(
      timings: _timings({
        'core': {
          'test/a_test.dart': 10,
          'test/b_test.dart': 8,
          'test/c_test.dart': 5,
          'test/d_test.dart': 4,
          'test/e_test.dart': 3,
        },
        'cli': {},
      }),
      prefix: '$_corePrefix/test',
      files: [for (final n in 'abcde'.split('')) '${n}_test.dart'],
    );
    // The fixture files sit under test/, so the paths are `test/<name>`.
    expect(await _shard(root, 'core', 2, 0), [
      'test/a_test.dart',
      'test/d_test.dart',
    ]);
    expect(await _shard(root, 'core', 2, 1), [
      'test/b_test.dart',
      'test/c_test.dart',
      'test/e_test.dart',
    ]);
  });

  // `dart test` starts files in the order given, so the longest file starts
  // first instead of setting the shard's end.
  test('--heaviest-first lists the heaviest file first, ties by path, and '
      'the default lists by path', () async {
    final root = await _fixture(
      timings: _timings({
        'core': {
          'test/a_test.dart': 1,
          'test/b_test.dart': 9,
          'test/c_test.dart': 5,
          'test/d_test.dart': 5,
        },
        'cli': {},
      }),
      prefix: '$_corePrefix/test',
      files: [for (final n in 'abcd'.split('')) '${n}_test.dart'],
    );
    expect(await _shard(root, 'core', 1, 0, flags: ['--heaviest-first']), [
      'test/b_test.dart',
      'test/c_test.dart',
      'test/d_test.dart',
      'test/a_test.dart',
    ]);
    expect(await _shard(root, 'core', 1, 0), [
      'test/a_test.dart',
      'test/b_test.dart',
      'test/c_test.dart',
      'test/d_test.dart',
    ]);
  });

  test(
    'a file the timing file lacks weighs the median of the known files',
    () async {
      final root = await _fixture(
        timings: _timings({
          'core': {
            'test/a_test.dart': 10,
            'test/b_test.dart': 2,
            'test/c_test.dart': 4,
            'test/gone_test.dart': 100,
          },
          'cli': {},
        }),
        prefix: '$_corePrefix/test',
        files: [for (final n in 'abcz'.split('')) '${n}_test.dart'],
      );
      expect(await _shard(root, 'core', 2, 0), ['test/a_test.dart']);
      expect(await _shard(root, 'core', 2, 1), [
        'test/b_test.dart',
        'test/c_test.dart',
        'test/z_test.dart',
      ]);
    },
  );

  test('with no known weights the files deal round-robin by path', () async {
    final root = await _fixture(
      timings: _timings({'core': {}, 'cli': {}}),
      prefix: '$_cliPrefix/test',
      files: [for (final n in 'abcd'.split('')) '${n}_test.dart'],
    );
    expect(await _shard(root, 'cli', 2, 0), [
      'test/a_test.dart',
      'test/c_test.dart',
    ]);
    expect(await _shard(root, 'cli', 2, 1), [
      'test/b_test.dart',
      'test/d_test.dart',
    ]);
  });

  test(
    'with every weight 0 no shard is empty and all files are listed',
    () async {
      final names = [for (final n in 'abcd'.split('')) '${n}_test.dart'];
      final root = await _fixture(
        timings: _timings({
          'core': {for (final name in names) 'test/$name': 0},
          'cli': {},
        }),
        prefix: '$_corePrefix/test',
        files: names,
      );
      for (final count in [3, 4]) {
        final shards = [
          for (var index = 0; index < count; index++)
            await _shard(root, 'core', count, index),
        ];
        for (final shard in shards) {
          expect(shard, isNotEmpty, reason: 'count $count');
        }
        expect([for (final shard in shards) ...shard]..sort(), [
          for (final name in names) 'test/$name',
        ], reason: 'count $count');
      }
    },
  );

  test(
    'only *_test.dart files under test/ are listed, nested included',
    () async {
      final root = await writeTree({
        _timingsPath: _timings({'core': {}, 'cli': {}}),
        '$_corePrefix/test/a_test.dart': '',
        '$_corePrefix/test/helpers/util.dart': '',
        '$_corePrefix/lib/x_test.dart': '',
        '$_corePrefix/test/src/deep/n_test.dart': '',
      });
      expect(await _shard(root, 'core', 1, 0), [
        'test/a_test.dart',
        'test/src/deep/n_test.dart',
      ]);
    },
  );

  group('bad input exits 1 with a message and prints nothing', () {
    final validTimings = _timings({'core': {}, 'cli': {}});
    final cases = <String, ({String? timings, List<String> args})>{
      'unknown suite': (timings: validTimings, args: ['web', '2', '0']),
      'index equal to count': (timings: validTimings, args: ['core', '2', '2']),
      'count 0': (timings: validTimings, args: ['core', '0', '0']),
      'count not a number': (timings: validTimings, args: ['core', 'x', '0']),
      'missing timing file': (timings: null, args: ['core', '2', '0']),
      'malformed timing file': (timings: '{', args: ['core', '2', '0']),
      'timing file without the suite key': (
        timings: '{"cli": {}}\n',
        args: ['core', '2', '0'],
      ),
      'wrong argument count': (timings: validTimings, args: ['core', '2']),
      'unknown flag': (
        timings: validTimings,
        args: ['core', '2', '0', '--fast'],
      ),
      'suite without a test folder': (
        timings: validTimings,
        args: ['cli', '1', '0'],
      ),
      'timing that is not a number': (
        timings: '{"core": {"test/a_test.dart": "x"}, "cli": {}}\n',
        args: ['core', '2', '0'],
      ),
      'negative timing': (
        timings: '{"core": {"test/a_test.dart": -1}, "cli": {}}\n',
        args: ['core', '2', '0'],
      ),
      'count above the file count': (
        timings: validTimings,
        args: ['core', '6', '0'],
      ),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      test(key, () async {
        final root = await writeTree({
          if (value.timings != null) _timingsPath: value.timings!,
          for (final n in 'abcde'.split(''))
            '$_corePrefix/test/${n}_test.dart': '',
        });
        final run = await _runTool(root, value.args);
        expect(run.exitCode, 1);
        expect(run.stdout, isEmpty);
        expect(run.stderr, startsWith('test_shard: '));
        if (value.timings == null) expect(run.stderr, contains(_timingsPath));
      });
    }
  });

  test('every repo test file runs in exactly one shard for each count, '
      'the same on every call', () async {
    final root = repoRoot();
    for (final (suite, package) in [
      ('core', _corePrefix),
      ('cli', _cliPrefix),
    ]) {
      final expected = _testFilesUnder(package);
      for (var count = 1; count <= 5; count++) {
        final shards = [
          for (var index = 0; index < count; index++)
            await _shard(root, suite, count, index),
        ];
        final union = [for (final shard in shards) ...shard];
        expect(union.toSet(), expected.toSet(), reason: '$suite $count');
        expect(union, hasLength(expected.length), reason: '$suite $count');
        for (final shard in shards) {
          expect(shard, isNotEmpty, reason: '$suite $count');
        }
        expect(await _shard(root, suite, count, 0), shards.first);
      }
    }
  });
}
