@Tags(['integration'])
library;

import 'dart:io';

import 'package:specstone_core/src/process_run_sync.dart';
import 'package:test/test.dart';

import '../helpers/git_repo.dart';
import '../helpers/temp_tree.dart';

ProcessResult _exited(int exitCode) => ProcessResult(1, exitCode, 'out', 'err');

void main() {
  group('requireExitStatus', () {
    for (final code in [0, 1, 128, 255, -9, -64]) {
      test('keeps $code, a status a POSIX child can return', () {
        final result = _exited(code);

        expect(
          requireExitStatus(
            result,
            executable: 'git',
            arguments: const ['init'],
            isWindows: false,
          ),
          same(result),
        );
      });
    }

    for (final code in [256, -65, 107616689, -1944161180]) {
      test('throws UnreadableExitCode for $code, no POSIX child status', () {
        expect(
          () => requireExitStatus(
            _exited(code),
            executable: 'git',
            arguments: const ['init'],
            isWindows: false,
          ),
          throwsA(
            isA<UnreadableExitCode>()
                .having((e) => e.executable, 'executable', 'git')
                .having((e) => e.arguments, 'arguments', ['init'])
                .having((e) => e.errorCode, 'errorCode', code)
                .having((e) => e.message, 'message', contains('47889')),
          ),
        );
      });
    }

    test('keeps any 32-bit code on Windows, where each one is real', () {
      final result = _exited(107616689);

      expect(
        requireExitStatus(
          result,
          executable: 'git',
          arguments: const ['init'],
          isWindows: true,
        ),
        same(result),
      );
    });
  });

  group('runProcessSync', () {
    test('reports exit 0 and the decoded stdout of a real child', () async {
      final root = await writeTree({});

      final result = runProcessSync(
        'git',
        ['--version'],
        workingDirectory: root.path,
        environment: cleanGitEnvironment(),
        includeParentEnvironment: false,
      );

      expect(result.exitCode, 0);
      expect(result.stdout, startsWith('git version '));
    }, skip: hasGit ? false : 'git missing');

    test('reports a non-zero exit and the stderr of a real child', () async {
      final root = await writeTree({});

      final result = runProcessSync(
        'git',
        ['rev-parse', '--verify', 'no-such-ref'],
        workingDirectory: root.path,
        environment: cleanGitEnvironment(),
        includeParentEnvironment: false,
      );

      expect(result.exitCode, 128);
      expect('${result.stderr}', isNotEmpty);
    }, skip: hasGit ? false : 'git missing');

    test('leaves stdout as bytes when stdoutEncoding is null', () async {
      final root = await writeTree({});

      final result = runProcessSync(
        'git',
        ['--version'],
        workingDirectory: root.path,
        stdoutEncoding: null,
      );

      expect(result.stdout, isA<List<int>>());
    }, skip: hasGit ? false : 'git missing');
  });
}
