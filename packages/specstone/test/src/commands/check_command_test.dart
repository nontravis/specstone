// The expected values are plan literals kept as written.
// ignore_for_file: lines_longer_than_80_chars

@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/code_fingerprint.dart';
import 'package:specstone_core/src/consistency_check/models/file_fingerprint.dart';
import 'package:specstone_core/src/templates/pack_manifest.dart';
import 'package:specstone_core/src/templates/shipped_pack_files.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../../../specstone_core/test/helpers/check_fixture.dart';
import '../../../../specstone_core/test/helpers/cold_node.dart'
    show coldHostCheckConfig;
import '../../../../specstone_core/test/helpers/posix_modes.dart'
    show unreadablePathSkipReason;
import '../../../../specstone_core/test/helpers/record_fixture.dart'
    show recordsRootTemplates;
import '../../../../specstone_core/test/helpers/shipped_pins.dart'
    show shippedPinsConfig;
import '../../../../specstone_core/test/helpers/target_fixture.dart';
import '../../../../specstone_core/test/helpers/write_fixture.dart'
    show getDoc, testHome;
import '../../helpers/built_cli.dart';
import '../../helpers/read_fixture.dart';
import '../../helpers/temp_tree.dart';
import '../../helpers/write_runner.dart';

/// Letters that put a design bundle over the read limit by a margin.
const _overBound = 88000;

Map<String, String> frWith(String line) => fr('verify_method: test', line);

const _parsingDiagram = 'sequenceDiagram\n  A->>B: ok';
const _refusedDiagram = 'sequenceDiagram\n  A->>B: ok\n  A->>B: x;y';
const _noNodeWarning = 'Mermaid parse skipped: node not found';

/// The doc line of the refused block's third line in [_architectureWith].
const _refusedDocLine = 17;

/// The layer that lifts the title and name rules off the technical diagram
/// section, so only the parse finding is left to read.
const _parseOnlyLayer = '''
sections:
  - id: technical_diagram
    lint:
      diagram:
        title: false
        names: false
''';

/// Returns the architecture doc with one parsing and one refused block.
Map<String, String> _architectureWith() => {
  '.specstone/config.yaml': '${coldHostCheckConfig()}${shippedPinsConfig()}',
  '.specstone/templates/architecture.yaml': _parseOnlyLayer,
  'docs/$loginArchitecture':
      '# Login architecture\n\n'
      '## Technical diagram\n\n```mermaid\n$_parsingDiagram\n```\n\n'
      '```mermaid\n$_refusedDiagram\n```\n\n## Components\n\n'
      '| Component | Responsibility |\n|---|---|\n| Sign-in page | Takes the form |\n',
};

/// Reports whether a `node` starts on this machine's `PATH`.
bool _nodeStarts() {
  try {
    return Process.runSync('node', ['--version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

/// Returns an environment whose own `PATH` key holds no `node`.
Future<Map<String, String>> _environmentWithoutNode() async {
  final empty = await Directory.systemTemp.createTemp('specstone_no_node_');
  addTearDown(() => empty.delete(recursive: true));
  final key = Platform.environment.keys.firstWhere(
    (k) => k.toUpperCase() == 'PATH',
    orElse: () => 'PATH',
  );
  if (!Platform.isWindows) return {key: empty.path};
  final system32 = '${Platform.environment['SystemRoot']}\\System32';
  return {key: '${empty.path};$system32'};
}

/// A config that gives the Node parse a budget of 1 s, written before `packs:`.
String _oneSecondBudgetConfig() =>
    'check:\n  mermaid_parse_timeout_seconds: 1\n${shippedPinsConfig()}';

/// Returns an environment whose `PATH` holds a `node` that sleeps for 30 s,
/// ahead of the real one.
Future<Map<String, String>> _environmentWithHangingNode() async {
  final shims = await Directory.systemTemp.createTemp('specstone_node_shim_');
  addTearDown(() => shims.delete(recursive: true));
  final shim = File('${shims.path}/node')
    ..writeAsStringSync('#!/bin/sh\nexec sleep 30\n');
  expect(Process.runSync('chmod', ['+x', shim.path]).exitCode, 0);
  return {'PATH': '${shims.path}:${Platform.environment['PATH']}'};
}

void main() {
  late String binary;

  setUpAll(() async {
    binary = await buildSpecstone();
  });

  test("a suspect finding's run line exits 0 when run as printed", () async {
    final edited = loginScenario2.replaceFirst('wrong password', 'wrong pass');
    final root = await writeCheckProject(
      extra: doc(loginStory, loginScenario2, edited),
    );
    final before = writeRunner(root);
    expect(await before.runner.run(['check']), 1);
    final printed = before.out
        .toString()
        .split('\n')
        .singleWhere((line) => line.startsWith('    run: '))
        .substring('    run: '.length);
    expect(printed, startsWith('specstone set '));

    final stamp = writeRunner(root);
    final arguments = printed.split(' ').skip(1).toList();
    expect(await stamp.runner.run(arguments), 0, reason: stamp.err.toString());

    // The stamp leaves the FR a draft, so its link now waits for the Owner.
    final after = writeRunner(root);
    expect(await after.runner.run(['check']), 1);
    expect(after.out.toString(), isNot(contains(': suspect: ')));
    expect(after.out.toString(), contains('(waits for the Owner)'));
    expect(
      after.out.toString(),
      contains(
        '    run: specstone approve fr:login/email_login/check_password',
      ),
    );
  });

  test('a clean project prints 0 findings and exits 0', () async {
    final (:runner, :out, :err) = readRunner(await writeCheckProject());
    expect(await runner.run(['check']), 0);
    expect(out.toString(), '0 findings\n');
    expect(err.toString(), isEmpty);
  });

  test(
    'check finds the same findings under Claude Code as outside it',
    () async {
      final project = await writeCheckProject(
        extra: {
          'docs/$loginFr':
              '${frWith('verify_method: maybe')['docs/$loginFr']}\n'
              '${'a' * _overBound}\n',
          'CLAUDE.md':
              '<!-- BEGIN specstone v1.0.0 -->\n@docs/$loginFr\n'
              '<!-- END specstone -->\n',
        },
      );
      final outside = writeRunner(project, environment: const {});
      final inside = writeRunner(
        project,
        environment: const {'CLAUDECODE': '1'},
      );

      final outsideExit = await outside.runner.run(['check']);
      final insideExit = await inside.runner.run(['check']);

      expect(outsideExit, 1);
      expect(insideExit, outsideExit);
      expect(inside.out.toString(), outside.out.toString());
      expect(inside.out.toString(), contains('field_value_mismatch'));
      expect(inside.out.toString(), contains('bundle_over_limit'));
    },
  );

  test('each finding prints on its own line before the count, and the check exits 1', () async {
    final (:runner, :out, :err) = readRunner(
      await writeCheckProject(extra: frWith('verify_method: maybe')),
    );
    expect(await runner.run(['check']), 1);
    expect(
      out.toString(),
      'fr:login/email_login/check_password: field_value_mismatch: verify_method is maybe; it takes test, analysis, inspection, or '
      'demonstration\n1 finding\n',
    );
  });

  test("--json gives each finding's kind, file, name, line, and message, and the count", () async {
    final (:runner, :out, :err) = readRunner(
      await writeCheckProject(extra: frWith('verify_method: maybe')),
    );
    expect(await runner.run(['check', '--json']), 1);
    final json = jsonDecode(out.toString()) as Map<String, Object?>;
    expect(json.keys, ['findings', 'count', 'warnings']);
    expect(json['count'], 1);
    expect((json['findings']! as List).single, {
      'kind': 'field_value_mismatch',
      'path': loginFr,
      'name': 'login/email_login/check_password',
      'line': 5,
      'message': 'verify_method is maybe; it takes test, analysis, inspection, or demonstration',
      'waitsFor': 'agent',
      'field': 'verify_method',
      'value': 'maybe',
    });
  });

  test('a file at a project spec doc path is typed and reports its template breaks', () async {
    const docPath = 'specs/DOMAIN.md';
    final (:runner, :out, :err) = readRunner(
      await writeCheckProject(
        extra: {'docs/$docPath': '# Project domain\n'},
        unstamped: {'docs/$docPath'},
      ),
    );
    expect(await runner.run(['check', '--json']), 1);
    final json = jsonDecode(out.toString()) as Map<String, Object?>;
    final ofDoc = [
      for (final f in (json['findings']! as List).cast<Map<String, Object?>>())
        if (f['path'] == docPath) f['kind'],
    ];
    expect(
      ofDoc.where((kind) => kind == 'required_section_missing'),
      hasLength(2),
    );
    expect(err.toString(), isEmpty);
  });

  test(
    'a blank and a missing required section share one key set in json',
    () async {
      final project = await writeCheckProject(
        extra: edit(loginFr, [
          ('## Rationale\n\nA wrong password must not sign in.\n\n', ''),
          (loginFrVerification, '## Verification\n'),
        ]),
      );
      final blankLine =
          File('${project.path}/docs/$loginFr')
              .readAsLinesSync()
              .indexWhere((text) => text == '## Verification') +
          1;
      final (:runner, :out, :err) = readRunner(project);
      expect(await runner.run(['check', '--json']), 1);
      final findings = [
        for (final f
            in ((jsonDecode(out.toString())
                        as Map<String, Object?>)['findings']!
                    as List)
                .cast<Map<String, Object?>>())
          if (f['path'] == loginFr && f['kind'] == 'required_section_missing')
            f,
      ];
      final missing = findings.singleWhere((f) => f['line'] == 1);
      final blank = findings.singleWhere((f) => f['line'] != 1);
      expect(blank['line'], blankLine);
      expect(blank.keys.toSet(), missing.keys.toSet());
      expect(err.toString(), isEmpty);
    },
  );

  group('code link', () {
    final current = fileCodeFingerprint(
      utf8.encode(checkProjectFiles()['app/lib/login.dart']!),
      path: 'app/lib/login.dart',
    );
    final appLib = folderCodeFingerprint([
      FileFingerprint(path: 'app/lib/login.dart', fingerprint: current),
    ]);

    // The record's other entry records its fingerprint, so the entry with
    // none is the project's one code finding.
    Future<Directory> project() => writeCheckProject(
      extra: edit(loginRecord, [
        (
          "email_login:app/lib/login.dart:SignInPage'",
          "email_login:app/lib/login.dart:SignInPage $current'",
        ),
      ]),
      unfingerprinted: {loginRecord},
    );

    test(
      'with no fingerprint counts toward no doc of list --suspect',
      () async {
        final (:runner, :out, :err) = readRunner(await project());

        expect(await runner.run(['list', 'fr', '--suspect']), 0);
        expect(out.toString(), isEmpty);
      },
    );

    test(
      'an implements file that refuses reading warns on stderr and in warnings, and the run goes on',
      skip: unreadablePathSkipReason(),
      () async {
        const warning =
            'app/lib/login.dart: cannot read the file; implements Symbols in it are not checked';
        final project = await writeCheckProject();
        final file = '${project.path}/app/lib/login.dart';
        Process.runSync('chmod', ['000', file]);
        addTearDown(() => Process.runSync('chmod', ['644', file]));

        final text = readRunner(project);
        final textStatus = await text.runner.run(['check']);
        final json = readRunner(project);
        final jsonStatus = await json.runner.run(['check', '--json']);

        expect(text.err.toString(), contains('⚠️ WARNING: $warning\n'));
        expect([textStatus, jsonStatus], everyElement(anyOf(0, 1)));
        final printed = jsonDecode(json.out.toString()) as Map;
        expect(printed['warnings'], contains(warning));
        expect(json.err.toString(), isEmpty);
      },
    );

    // The first entry records a fingerprint the file no longer has; the
    // second records the current one.
    Future<Directory> suspectProject() => writeCheckProject(
      extra: edit(loginRecord, [
        (
          "email_login:app/lib/login.dart:SignInPage'",
          "email_login:app/lib/login.dart:SignInPage 0123456789ab'",
        ),
        (
          "email_login/check_password:app/lib/login.dart:checkPassword'",
          "email_login/check_password:app/lib/login.dart:checkPassword $current'",
        ),
        ('  - app/lib/\n', '  - app/lib/ $appLib\n'),
      ]),
      unfingerprinted: {loginRecord},
    );

    test(
      'a code_suspect link counts toward no doc of list --suspect',
      () async {
        final project = await suspectProject();
        final checked = readRunner(project);
        expect(await checked.runner.run(['check']), 1);
        expect(checked.out.toString(), contains(': code_suspect: '));

        final (:runner, :out, :err) = readRunner(project);

        expect(await runner.run(['list', 'fr', '--suspect']), 0);
        expect(out.toString(), isEmpty);
      },
    );

    test('a run with one code_suspect and no other finding exits 1', () async {
      final (:runner, :out, :err) = readRunner(await suspectProject());

      expect(await runner.run(['check']), 1, reason: out.toString());
      final lines = out.toString().trimRight().split('\n');
      final findingLines = [
        for (final line in lines)
          if (RegExp(r'^\S+: [a-z_]+: ').hasMatch(line)) line,
      ];
      expect(findingLines, hasLength(1), reason: out.toString());
      expect(findingLines.single, contains(': code_suspect: '));
      expect(lines.last, '1 finding');
    });
  });

  test('outside a project check --json exits 78 with project_not_found and prints nothing on stdout', () async {
    final (:runner, :out, :err) = readRunner(await writeTree({}));
    expect(await runner.run(['check', '--json']), 78);
    expect(out.toString(), isEmpty);
    expect(
      (jsonDecode(err.toString()) as Map)['error'],
      containsPair('code', 'project_not_found'),
    );
  });

  test('a pack pin fault and a template syntax fault exit 78 with their own codes and no finding', () async {
    for (final (extra, code) in [
      (
        {'.specstone/config.yaml': 'packs:\n  prd-core: 9.9.9\n'},
        'pack_pin_newer',
      ),
      (
        {'.specstone/templates/fr.yaml': 'sections: [unclosed\n'},
        'yaml_syntax',
      ),
    ]) {
      final (:runner, :out, :err) = readRunner(
        await writeCheckProject(extra: extra),
      );
      expect(await runner.run(['check', '--json']), 78, reason: code);
      expect(out.toString(), isEmpty, reason: code);
      expect(
        (jsonDecode(err.toString()) as Map)['error'],
        containsPair('code', code),
      );
    }
  });

  test(
    'an index the refresh cannot write is index_not_writable, exit 73, with no finding',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await writeCheckProject();
      expect(await readRunner(project).runner.run(['check']), 0);
      final index = File('${project.path}/.specstone/index.sqlite');
      Process.runSync('chmod', ['444', index.path]);
      addTearDown(() => Process.runSync('chmod', ['644', index.path]));
      File('${project.path}/docs/$loginFeature')
          .writeAsStringSync('# Login v2\n');

      final (:runner, :out, :err) = readRunner(project);

      expect(await runner.run(['check', '--json']), 73);
      expect(out.toString(), isEmpty);
      expect(
        (jsonDecode(err.toString()) as Map)['error'],
        containsPair('code', 'index_not_writable'),
      );
    },
  );

  test(
    'a #<section key> or an @<hash> after a name checks the whole doc',
    () async {
      final project = await writeCheckProject();
      for (final (whole, target) in [
        ('login', 'login#problem'),
        ('feature:login', 'feature:login@0123456789ab'),
      ]) {
        final plain = readRunner(project);
        final plainStatus = await plain.runner.run(['check', whole]);
        final part = readRunner(project);
        expect(
          await part.runner.run(['check', target]),
          plainStatus,
          reason: target,
        );
        expect(part.out.toString(), plain.out.toString(), reason: target);
        expect(part.err.toString(), plain.err.toString(), reason: target);
      }
    },
  );

  test('an unknown option prints the usage on stderr and exits 64', () async {
    final (:runner, :out, :err) = readRunner(await writeCheckProject());
    expect(await runner.run(['check', '--fix']), 64);
    expect(
      err.toString(),
      startsWith('Could not find an option named "--fix".'),
    );
    expect(err.toString(), contains('Usage: specstone check [<target>]'));
    expect(out.toString(), isEmpty);
    final twoTargets = readRunner(await writeCheckProject());
    expect(await twoTargets.runner.run(['check', 'a', 'b']), 64);
  });

  test('a name with a #suffix that no doc carries is doc_not_found, exit 64, with no finding', () async {
    final (:runner, :out, :err) = readRunner(await writeCheckProject());
    expect(await runner.run(['check', 'nothere#x', '--json']), 64);
    expect(out.toString(), isEmpty);
    expect(
      (jsonDecode(err.toString()) as Map)['error'],
      containsPair('code', 'doc_not_found'),
    );
  });

  test('coverage on while the record type has no enabled matrix section exits 78 with no finding', () async {
    final (:runner, :out, :err) = readRunner(
      await writeCheckProject(
        extra: {
          '.specstone/config.yaml':
              '${shippedPinsConfig()}verification_coverage: true\n',
          '.specstone/templates/implementation.yaml': 'sections:\n  - {id: verification_matrix, header: Matrix, disabled: true}\n',
        },
      ),
    );
    expect(await runner.run(['check', '--json']), 78);
    expect(out.toString(), isEmpty);
    expect(
      (jsonDecode(err.toString()) as Map)['error'],
      allOf(
        containsPair('code', 'unknown_value'),
        containsPair('key', 'verification_coverage'),
      ),
    );
  });

  test('a name no doc carries refuses, exit 64, no finding', () async {
    final (:runner, :out, :err) = readRunner(await writeCheckProject());
    expect(await runner.run(['check', 'login/emial_login']), 64);
    expect(
      err.toString(),
      'no doc carries the name login/emial_login\n'
      'run: specstone check user_story:login/email_login\n',
    );
    expect(out.toString(), isEmpty);
  });

  test('an unknown doc type exits 64; outside a project exits 78', () async {
    final inside = readRunner(await writeCheckProject());
    expect(await inside.runner.run(['check', 'nope:login']), 64);
    final outside = readRunner(await writeTree({}));
    expect(await outside.runner.run(['check']), 78);
    expect(outside.err.toString(), startsWith('no Specstone project'));
    expect(outside.out.toString(), isEmpty);
  });

  test(
    'a warning no finding states goes to stderr, and to warnings under --json',
    () async {
      Future<Directory> damaged() async {
        final project = await writeCheckProject();
        File('${project.path}/.specstone/index.sqlite')
            .writeAsStringSync('not a database');
        return project;
      }

      final text = readRunner(await damaged());
      expect(await text.runner.run(['check']), 0);
      expect(text.err.toString(), startsWith('⚠️ WARNING: '));
      final json = readRunner(await damaged());
      expect(await json.runner.run(['check', '--json']), 0);
      expect(
        (jsonDecode(json.out.toString()) as Map)['warnings'],
        hasLength(1),
      );
    },
  );

  test('--json with no warning carries an empty warnings array', () async {
    final run = readRunner(await writeCheckProject());
    expect(await run.runner.run(['check', '--json']), 0);
    expect((jsonDecode(run.out.toString()) as Map)['warnings'], <Object>[]);
  });

  test(
    '--json --out puts a warning in the header and keeps stderr empty',
    () async {
      final project = await writeCheckProject();
      File('${project.path}/.specstone/index.sqlite')
          .writeAsStringSync('not a database');
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--json', '--out']), 0);
      expect((jsonDecode(run.out.toString()) as Map)['warnings'], hasLength(1));
      expect(run.err.toString(), isEmpty);
    },
  );

  test(
    'a write lock held past the busy timeout exits 75 with the JSON envelope',
    () async {
      final project = await writeCheckProject();
      expect(await readRunner(project).runner.run(['check']), 0);
      final holder = sqlite3.open('${project.path}/.specstone/index.sqlite')
        ..execute('BEGIN IMMEDIATE');
      addTearDown(
        () => holder
          ..execute('ROLLBACK')
          ..close(),
      );
      File('${project.path}/docs/$loginFeature')
          .writeAsStringSync('# Login v2\n');
      final (:runner, :out, :err) = readRunner(
        project,
        busyTimeout: const Duration(milliseconds: 200),
      );
      expect(await runner.run(['check', '--json']), 75);
      expect(
        (jsonDecode(err.toString()) as Map)['error'],
        containsPair('code', 'index_busy'),
      );
      expect(out.toString(), isEmpty);
    },
  );

  test(
    'check names the drifted file and its fix, and format clears it',
    () async {
      final project = await writeCheckProject(
        extra: fr(
          'A wrong password must not sign in.\n',
          'A wrong password must not sign in.\n\n| Case       | Result  |\n|------------|---------|\n| wrong      | refused |\n',
        ),
      );
      final drifted = readRunner(project);
      expect(await drifted.runner.run(['check']), 1);
      expect(
        drifted.out.toString(),
        'fr:login/email_login/check_password: format_drift: the file differs from what `specstone format` writes\n'
        '    run: specstone format $loginFr\n1 finding\n',
      );

      final printedFix = RegExp(r'run: specstone format (\S+)')
          .firstMatch(drifted.out.toString())!
          .group(1)!;
      final formatted = readRunner(project);
      expect(await formatted.runner.run(['format', printedFix]), 0);

      final clean = readRunner(project);
      expect(await clean.runner.run(['check']), 0);
      expect(clean.out.toString(), '0 findings\n');
    },
  );

  test('check names a stale generated block at its marker, for the Agent, and format clears it', () async {
    // D5: the finding sits at the opening marker, waits for the Agent, and names the fix.
    final project = await writeCheckProject(
      extra: edit('prds/FEATURES.md', [
        ('| implemented | 1/1 |', '| implemented | 0/1 |'),
      ]),
    );
    const staleLine =
        'features:features#features: generated_block_stale: generated block feature_catalog is stale\n'
        '    run: specstone format prds/FEATURES.md';

    final text = readRunner(project);
    expect(await text.runner.run(['check']), 1);
    expect(text.out.toString(), '$staleLine\n1 finding\n');

    final json = readRunner(project);
    expect(await json.runner.run(['check', '--json']), 1);
    final finding =
        ((jsonDecode(json.out.toString()) as Map<String, Object?>)['findings']!
                as List)
            .single;
    expect(finding, {
      'kind': 'generated_block_stale',
      'path': 'prds/FEATURES.md',
      'name': 'features',
      'line': 9,
      'message': 'generated block feature_catalog is stale',
      'waitsFor': 'agent',
      'run': ['specstone format prds/FEATURES.md'],
    });

    expect(
      await readRunner(project).runner.run(['format', 'prds/FEATURES.md']),
      0,
    );
    final clean = readRunner(project);
    expect(await clean.runner.run(['check']), 0);
    expect(clean.out.toString(), '0 findings\n');
  });

  test('set --field and format keep a repeated doc_ref value and one naming its own doc', () async {
    final project = await writeCheckProject();
    final bases = getDoc(project, 'feature:login')['bases']! as Map;
    final base = (bases['fields']! as Map)['depends_on']! as String;
    final (:runner, :out, :err) = writeRunner(
      project,
      console: FakeConsole(input: '[login, login]\n'),
    );
    expect(
      await runner.run(['set', 'feature:login@$base', '--field', 'depends_on']),
      0,
      reason: err.toString(),
    );
    const kept = 'depends_on:\n  - login\n  - login\n';
    final file = File('${project.path}/docs/$loginFeature');
    expect(file.readAsStringSync(), contains(kept));

    final formatted = readRunner(project);
    expect(await formatted.runner.run(['format', 'docs/$loginFeature']), 0);
    expect(file.readAsStringSync(), contains(kept));
  });

  group('--target', () {
    // The shared API doc stays out, so only the feature and the twins speak.
    Future<Directory> twinProject() =>
        writeTwinProject(without: {'docs/$loginApi'});

    test(
      'check --target jaspr keeps the shared docs and jaspr, --json too',
      () async {
        final (:runner, :out, :err) = readRunner(await twinProject());
        expect(await runner.run(['check', '--target', 'jaspr', '--json']), 1);
        final findings =
            (jsonDecode(out.toString()) as Map<String, Object?>)['findings']!
                as List;
        expect(
          {for (final f in findings) (f as Map<String, Object?>)['path']},
          {loginFeature, jasprArchitecture},
        );
        expect(err.toString(), isEmpty);
      },
    );

    test(
      'a --target name targets: lacks is argument_invalid, exit 64, no finding',
      () async {
        final (:runner, :out, :err) = readRunner(await twinProject());
        expect(await runner.run(['check', '--target', 'web']), 64);
        expect(
          err.toString(),
          '--target web: the code targets are flutter, jaspr\n',
        );
        expect(out.toString(), isEmpty);
      },
    );

    const missing =
        '--target needs a code target name: the code targets are flutter, jaspr';

    test('--target with no value is argument_missing naming the targets, exit 64, no finding', () async {
      for (final args in [
        ['check', '--target'],
        ['check', '--target', '--json'],
      ]) {
        final (:runner, :out, :err) = readRunner(await twinProject());
        expect(await runner.run(args), 64, reason: '$args');
        expect(out.toString(), isEmpty, reason: '$args');
        if (args.contains('--json')) {
          expect((jsonDecode(err.toString()) as Map)['error'], {
            'code': 'argument_missing',
            'message': missing,
          });
        } else {
          expect(err.toString(), '$missing\n');
        }
      }
    });

    test(
      'another command with --target and no value answers the same',
      () async {
        final (:runner, :out, :err) = readRunner(await twinProject());
        expect(await runner.run(['structure', '--target']), 64);
        expect(err.toString(), '$missing\n');
        expect(out.toString(), isEmpty);
      },
    );
  });

  group('two targets', () {
    const layer =
        'id: implementation\n'
        'description: One feature record per target.\n'
        'path: specs/f{nn}_{slug}/IMPLEMENTATION.md\n'
        'parent: feature\n'
        'per_target: true\n'
        'fields:\n'
        '  - id: statuses\n'
        '    type: record_status\n'
        '    list: true\n'
        '  - id: implements\n'
        '    type: output_ref\n'
        '    list: true\n'
        '    pointer: item_exact\n';
    const flutterRecord = 'specs/flutter/f01_login/IMPLEMENTATION.md';
    const jasprRecord = 'specs/jaspr/f01_login/IMPLEMENTATION.md';
    const item = 'email_login/check_password';
    const story = 'email_login';
    const code = '$item:app/lib/login.dart:checkPassword';

    String record(List<String> statuses, [List<String> paths = const []]) =>
        '---\nstatuses:\n${[for (final s in statuses) "  - '$s'\n"].join()}'
        '${paths.isEmpty ? '' : 'implements:\n${[for (final p in paths) "  - '$p'\n"].join()}'}'
        '---\n\n# Record\n';

    /// Writes the twin project with the flutter and jaspr records.
    Future<Directory> project({
      required String flutter,
      required String jaspr,
    }) => writeTwinProject(
      extra: {
        '.specstone/templates/implementation.yaml': layer,
        'docs/$flutterRecord': flutter,
        'docs/$jasprRecord': jaspr,
      },
    );

    /// Runs `check --json` and returns the findings of [kinds].
    Future<List<Map<String, Object?>>> checked(
      Directory dir,
      Set<String> kinds,
    ) async {
      final (:runner, :out, :err) = readRunner(dir);
      await runner.run(['check', '--json']);
      final all =
          (jsonDecode(out.toString()) as Map<String, Object?>)['findings']!
              as List;
      return [
        for (final f in all)
          if (kinds.contains((f as Map<String, Object?>)['kind'])) f,
      ];
    }

    final flutterDone = record(['$item:implemented'], [code]);

    test('a story a target skips with a reason has no finding, and the tree shows it skipped', () async {
      final dir = await project(
        flutter: flutterDone,
        jaspr: record(['$story:skipped:no jaspr sign-in']),
      );
      final findings = await checked(dir, {
        'implements_missing',
        'record_entry_unresolved',
        'record_entry_duplicate',
        'skip_reason_missing',
        'skip_with_code',
        'entry_under_skip',
        'feature_status_written',
      });
      expect(findings, isEmpty);

      final (:runner, :out, :err) = readRunner(dir);
      expect(await runner.run(['structure', 'login', '--target', 'jaspr']), 0);
      final storyLine = out
          .toString()
          .split('\n')
          .singleWhere((l) => l.trimLeft().startsWith('user_story:'));
      expect(storyLine, contains(' · skipped · '));
      expect(storyLine, isNot(contains('planned')));
    });
  });

  group('--repeats', () {
    const clause =
        'a bundle over the budget prints no doc text and exits with status zero';
    const frEdge = 'An empty password → refused.';
    const nfStatement = 'The system shall sign in within 1 s.';

    Future<Directory> repeating() => writeCheckProject(
      extra: {
        ...doc(
          loginFr,
          frEdge,
          'When the Agent runs it → it shows $clause for the Agent.',
        ),
        ...doc(
          loginNf,
          nfStatement,
          'The system shall hold, with $clause, within 1 s.',
        ),
      },
    );

    Future<ProcessResult> spawn(Directory project, List<String> args) =>
        runSpecstone(binary, [
          'check',
          ...args,
        ], workingDirectory: project.path);

    int lineOf(Directory project, String docPath, String needle) =>
        File('${project.path}/docs/$docPath')
            .readAsLinesSync()
            .indexWhere((line) => line.contains(needle)) +
        1;

    test('--repeats prints the group, one line per item, then the count line, and exits 0', () async {
      final project = await repeating();
      final result = await spawn(project, ['--repeats']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(
        result.stdout,
        'repeat: "$clause"\n'
        'fr:login/email_login/check_password#edge_cases: E01\n'
        'nf:login/email_login/sign_in_time#statement: —\n'
        '1 repeat group\n',
      );
    });

    test('--json prints the repeats and the count', () async {
      final project = await repeating();
      final result = await spawn(project, ['--repeats', '--json']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(jsonDecode(result.stdout as String), {
        'repeats': [
          {
            'run': clause,
            'items': [
              {
                'path': loginFr,
                'name': 'login/email_login/check_password',
                'line': lineOf(project, loginFr, 'E01'),
                'item': 'E01',
              },
              {
                'path': loginNf,
                'name': 'login/email_login/sign_in_time',
                'line': lineOf(project, loginNf, 'The system shall hold'),
                'item': null,
              },
            ],
          },
        ],
        'count': 1,
        'warnings': <Object>[],
      });
    });

    test('no repeat prints 0 repeat groups and exits 0', () async {
      final result = await spawn(await writeCheckProject(), ['--repeats']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, '0 repeat groups\n');
    });

    test(
      'a plain check prints no repeat group and no finding for the repeat',
      () async {
        final result = await spawn(await repeating(), []);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        expect(result.stdout, '0 findings\n');
      },
    );

    test('--repeats prints no finding of the other rules', () async {
      final project = await writeCheckProject(
        extra: frWith('verify_method: maybe'),
      );
      final result = await spawn(project, ['--repeats']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, '0 repeat groups\n');
    });

    test('a read-session warning goes to stderr, and to warnings under --json, as for a plain check', () async {
      Future<Directory> damaged() async {
        final project = await repeating();
        File('${project.path}/.specstone/index.sqlite')
            .writeAsStringSync('not a database');
        return project;
      }

      final text = readRunner(await damaged());
      expect(await text.runner.run(['check', '--repeats']), 0);
      expect(text.err.toString(), startsWith('⚠️ WARNING: '));
      expect(text.out.toString(), startsWith('repeat: "$clause"\n'));
      final json = readRunner(await damaged());
      expect(await json.runner.run(['check', '--repeats', '--json']), 0);
      final printed = jsonDecode(json.out.toString()) as Map;
      expect(printed['warnings'], hasLength(1));
      expect(printed['count'], 1);
    });

    test('--target jaspr keeps the shared docs and the jaspr twin, and drops the flutter twin', () async {
      const invariant =
          '# Login domain\n\n## Entities\n\n- Account\n\n## Invariants\n\n';
      final project = await writeTwinProject(
        extra: {
          ...doc(
            loginFr,
            frEdge,
            'When the Agent runs it → it shows $clause for the Agent.',
          ),
          'docs/specs/flutter/f01_login/DOMAIN.md':
              '$invariant- **INV-6** Every run: $clause, in short.\n',
          'docs/specs/jaspr/f01_login/DOMAIN.md':
              '$invariant- **INV-6** Every run: $clause, in short.\n',
        },
      );
      final (:runner, :out, :err) = readRunner(project);
      expect(
        await runner.run(['check', '--repeats', '--target', 'jaspr', '--json']),
        0,
        reason: err.toString(),
      );
      final repeats = (jsonDecode(out.toString()) as Map)['repeats']! as List;
      expect(
        [
          for (final i in (repeats.single as Map)['items']! as List)
            (i as Map)['path'],
        ],
        [loginFr, 'specs/jaspr/f01_login/DOMAIN.md'],
      );
    });

    test('a config pin fault and a template fault exit as the plain check does, with nothing on stdout', () async {
      final faults = <Map<String, String>>[
        {'.specstone/config.yaml': 'packs:\n  prd-core: 9.9.9\n'},
        {'.specstone/templates/fr.yaml': 'sections: [unclosed\n'},
      ];
      for (final fault in faults) {
        final project = await writeCheckProject(extra: fault);
        final plain = readRunner(project);
        final plainStatus = await plain.runner.run(['check']);
        final repeats = readRunner(project);
        expect(
          await repeats.runner.run(['check', '--repeats']),
          plainStatus,
          reason: '$fault',
        );
        expect(plainStatus, isNot(0), reason: '$fault');
        expect(repeats.out.toString(), isEmpty);
        expect(repeats.err.toString(), plain.err.toString());
      }
    });

    test(
      'outside a project it exits 78 and prints no project was found',
      () async {
        final result = await spawn(await writeTree({}), ['--repeats']);
        expect(result.exitCode, 78);
        expect(result.stderr, startsWith('no Specstone project'));
        expect(result.stdout, isEmpty);
      },
    );
  });

  group('skill and agent files', () {
    Future<ProcessResult> run(Directory root, List<String> args) =>
        runSpecstone(
          binary,
          args,
          workingDirectory: root.path,
          environment: {
            'HOME': testHome().path,
            'USERPROFILE': testHome().path,
          },
        );

    /// Returns a project `init` set up, in a new temp folder.
    Future<Directory> initProject() async {
      final root = await Directory.systemTemp.createTemp('specstone_check_');
      addTearDown(() => root.delete(recursive: true));
      final init = await run(root, ['init']);
      expect(init.exitCode, 0, reason: '${init.stdout}\n${init.stderr}');
      return root;
    }

    /// Returns the `agent_block_stale` lines of a whole-project check.
    Future<List<String>> staleLines(
      Directory root, [
      List<String> target = const [],
    ]) async {
      final result = await run(root, ['check', ...target]);
      expect(result.exitCode, anyOf(0, 1), reason: '${result.stderr}');
      return [
        for (final line in (result.stdout as String).split('\n'))
          if (line.contains(': agent_block_stale: ')) line,
      ];
    }

    test('a fresh init project has no finding', () async {
      expect(await staleLines(await initProject()), isEmpty);
    });
  });

  group('a leftover section of a folded doc type', () {
    String homeOf(String sectionId) => PackManifest.parse(
      utf8.decode(shippedPackFiles['software-tech/pack.yaml']!),
      file: 'packs/software-tech/pack.yaml',
    ).leftoverHomes.firstWhere((e) => e.sectionId == sectionId).home;

    Future<Map<Object?, Object?>> undeclaredFinding(
      String docPath,
      String text,
    ) async {
      final project = await writeCheckProject(
        extra: {'docs/$docPath': text},
        unstamped: {'docs/$docPath'},
      );
      final run = await runSpecstone(
        binary,
        ['check', '--json'],
        workingDirectory: project.path,
        environment: {'HOME': testHome().path, 'USERPROFILE': testHome().path},
      );
      final findings =
          (jsonDecode(run.stdout as String) as Map)['findings']! as List;
      return findings.cast<Map<Object?, Object?>>().singleWhere(
        (f) => f['kind'] == 'section_undeclared',
        orElse: () => fail('no section_undeclared in ${run.stdout}'),
      );
    }

    test('an ARCHITECTURE.md still holding Component details gets its leftover home as fix', () async {
      final finding = await undeclaredFinding(
        loginArchitecture,
        '# Login architecture\n\n## Technical diagram\n\nOne box.\n\n'
        '## Components\n\n| Component | Responsibility |\n|---|---|\n'
        '| Sign-in page | Takes the form |\n\n'
        '## Component details\n\nThe page posts the form.\n',
      );

      expect(finding['header'], 'Component details');
      expect(finding['fix'], homeOf('component_details'));
    });
  });

  group('an old marketing competitor file', () {
    test('an old marketing competitor file is untyped_doc with the competitor home as fix', () async {
      const oldFile = 'specs/marketing/competitors/acme.md';
      final project = await writeCheckProject(
        extra: {
          '.specstone/config.yaml': shippedPinsConfig([
            'prd-core',
            'software-tech',
            'marketing',
          ]),
          'docs/$oldFile': '# Acme\n\n## Offer\n\nA plan.\n',
        },
        unstamped: {'docs/$oldFile'},
      );
      final run = await runSpecstone(
        binary,
        ['check', '--json'],
        workingDirectory: project.path,
        environment: {'HOME': testHome().path, 'USERPROFILE': testHome().path},
      );
      final findings =
          (jsonDecode(run.stdout as String) as Map)['findings']! as List;
      final finding = findings.cast<Map<Object?, Object?>>().singleWhere(
        (f) => f['kind'] == 'untyped_doc' && f['path'] == oldFile,
        orElse: () => fail('no untyped_doc for $oldFile in ${run.stdout}'),
      );

      expect(
        finding['fix'],
        PackManifest.parse(
          utf8.decode(shippedPackFiles['marketing/pack.yaml']!),
          file: 'packs/marketing/pack.yaml',
        ).leftoverHomes.single.home,
      );
    });
  });

  group('a layer file of a folded doc type', () {
    const layerLine = '.specstone/templates/x.yaml:1: layer_doc_type_dropped: ';

    Future<List<String>> droppedLines(Directory project, Directory home) async {
      final result = await runSpecstone(
        binary,
        ['check'],
        workingDirectory: project.path,
        environment: {'HOME': home.path, 'USERPROFILE': home.path},
      );
      expect(result.exitCode, anyOf(0, 1), reason: '${result.stderr}');
      return [
        for (final line in (result.stdout as String).split('\n'))
          if (line.contains(': layer_doc_type_dropped: ')) line,
      ];
    }

    test('check prints one finding line for the file with the owner wait, and none once the file is deleted', () async {
      final project = await writeCheckProject(
        extra: {
          '.specstone/config.yaml': '${shippedPinsConfig()}  acme: 1.2.0\n',
          '.specstone/templates/x.yaml': 'description: X.\n',
        },
      );
      final home = await writeTree({
        '.specstone/packs/acme/pack.yaml':
            'name: acme\nversion: 1.2.0\nextends: software-tech\n'
            'migrations:\n  - from: 1.0.0\n    steps:\n'
            '      - merge_doc: {from: {id: x, path: specs/X.md}, to: fr, '
            'sections: [{from: {id: moves, header: Moves}, to: statement}]}\n',
      });

      final lines = await droppedLines(project, home);

      expect(lines, hasLength(1), reason: '$lines');
      expect(lines.single, startsWith(layerLine));
      expect(lines.single, endsWith(' (waits for the Owner)'));
      File('${project.path}/.specstone/templates/x.yaml').deleteSync();
      expect(await droppedLines(project, home), isEmpty);
    });
  });

  group('--out', () {
    Future<Directory> oneFinding() =>
        writeCheckProject(extra: frWith('verify_method: maybe'));

    test('writes the report to .specstone/reports/check.all.txt, prints one header line, and exits 1', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      expect(
        await run.runner.run(['check', '--out']),
        1,
        reason: run.err.toString(),
      );
      final file = File('${project.path}/.specstone/reports/check.all.txt');
      expect(file.readAsStringSync(), endsWith('1 finding\n'));
      expect(file.readAsStringSync(), contains('field_value_mismatch'));
      final lines = run.out.toString().trimRight().split('\n');
      expect(lines, hasLength(1));
      expect(lines.single, startsWith('==> check: '));
      expect(lines.single, contains(file.resolveSymbolicLinksSync()));
    });

    test('the stdout header reads ==> check: <lines> lines, <tokens> tokens · <path> <==', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--out']), 1);
      final file = File('${project.path}/.specstone/reports/check.all.txt');
      final path = file.resolveSymbolicLinksSync();
      final header = RegExp(
        '^==> check: (\\d+) lines, (\\d+) tokens · ${RegExp.escape(path)} <==\\n\$',
      ).firstMatch(run.out.toString());
      expect(header, isNotNull, reason: run.out.toString());
      expect(int.parse(header!.group(1)!), file.readAsLinesSync().length);
      expect(int.parse(header.group(2)!), greaterThan(0));
    });

    test('a target with --json --out writes the JSON report and prints out, lines, and tokens', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      expect(
        await run.runner.run(['check', 'feature:login', '--json', '--out']),
        1,
        reason: run.err.toString(),
      );
      final file = File(
        '${project.path}/.specstone/reports/check.feature-login.json',
      );
      final report =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect(report['count'], 1);
      final printed = jsonDecode(run.out.toString()) as Map<String, Object?>;
      expect(printed['out'], file.resolveSymbolicLinksSync());
      expect(printed['lines'], isA<int>());
      expect(printed['tokens'], isA<int>());
    });

    test('--out "" is argument_invalid, exit 64, and writes no file', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--out', '']), 64);
      expect(run.out.toString(), isEmpty);
      expect(
        Directory('${project.path}/.specstone/reports').existsSync(),
        isFalse,
      );
    });

    test('a relative --out path writes there and exits 1', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      final relative = ['out', 'check.txt'].join(Platform.pathSeparator);
      expect(
        await run.runner.run(['check', '--out', relative]),
        1,
        reason: run.err.toString(),
      );
      final file = File(
        [project.path, 'out', 'check.txt'].join(Platform.pathSeparator),
      );
      expect(file.readAsStringSync(), endsWith('1 finding\n'));
      expect(run.out.toString(), contains(file.resolveSymbolicLinksSync()));
    });

    test('--out <folder>/reports/check.gate.ab12cd.txt writes that file and exits 1 on findings', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      final target = [
        project.path,
        '.specstone',
        'reports',
        'check.gate.ab12cd.txt',
      ].join(Platform.pathSeparator);
      expect(
        await run.runner.run(['check', '--out', target]),
        1,
        reason: run.err.toString(),
      );
      final file = File(target);
      expect(file.readAsStringSync(), contains('field_value_mismatch'));
      expect(file.readAsStringSync(), endsWith('1 finding\n'));
      expect(run.out.toString(), startsWith('==> check: '));
      expect(run.out.toString(), contains(file.resolveSymbolicLinksSync()));
      expect(
        File(
          [
            project.path,
            '.specstone',
            'reports',
            'check.all.txt',
          ].join(Platform.pathSeparator),
        ).existsSync(),
        isFalse,
      );
    });

    test('a given --out under .specstone/ outside bundles/ and reports/ exits 73 and the config stays whole', () async {
      final project = await oneFinding();
      final config = File('${project.path}/.specstone/config.yaml');
      final before = config.readAsBytesSync();
      final target = [
        project.path,
        '.specstone',
        'check.gate.ab12cd.txt',
      ].join(Platform.pathSeparator);
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--out', target]), 73);
      expect(run.out.toString(), isEmpty);
      expect(File(target).existsSync(), isFalse);
      expect(config.readAsBytesSync(), before);
    });

    test('--out into the docs root exits 73 and writes nothing', () async {
      final project = await oneFinding();
      final run = readRunner(project);
      final relative = ['docs', 'check.txt'].join(Platform.pathSeparator);
      expect(await run.runner.run(['check', '--out', relative]), 73);
      expect(run.out.toString(), isEmpty);
      expect(
        File([project.path, 'docs', 'check.txt'].join(Platform.pathSeparator))
            .existsSync(),
        isFalse,
      );
    });

    test('--repeats --out writes the repeats text', () async {
      final project = await oneFinding();
      final stdout = readRunner(project);
      expect(await stdout.runner.run(['check', '--repeats']), 0);
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--repeats', '--out']), 0);
      final file = File(
        [
          project.path,
          '.specstone',
          'reports',
          'check-repeats.all.txt',
        ].join(Platform.pathSeparator),
      );
      expect(file.readAsStringSync(), stdout.out.toString());
    });

    test('a warning still goes to stderr', () async {
      final project = await writeCheckProject();
      File('${project.path}/.specstone/index.sqlite')
          .writeAsStringSync('not a database');
      final run = readRunner(project);
      expect(await run.runner.run(['check', '--out']), 0);
      expect(run.err.toString(), startsWith('⚠️ WARNING: '));
    });
  });

  group('a record under .specstone/records/', () {
    const record = '.specstone/records/f01_login/IMPLEMENTATION.md';

    Future<Directory> recordProject() => writeCheckProject(
      extra: {
        ...recordsRootTemplates,
        record: checkProjectFiles()[loginRecord]!,
      },
    );

    test('check reads the record: a clean record is 0 findings, a broken one names its address', () async {
      final clean = await recordProject();
      final ok = await runSpecstone(binary, [
        'check',
      ], workingDirectory: clean.path);
      expect(ok.exitCode, 0, reason: '${ok.stdout}\n${ok.stderr}');
      expect(ok.stdout, '0 findings\n');

      final broken = await writeCheckProject(
        extra: {
          ...recordsRootTemplates,
          record: checkProjectFiles()[loginRecord]!.replaceFirst(
            'email_login/check_password:implemented',
            'email_login/check_pasword:implemented',
          ),
        },
      );
      final bad = await runSpecstone(binary, [
        'check',
      ], workingDirectory: broken.path);
      expect(bad.exitCode, 1, reason: '${bad.stdout}\n${bad.stderr}');
      expect(bad.stdout, contains('implementation:login'));
      expect(bad.stdout, isNot(contains(record)));
    });

    test('context and get reach the record by its address', () async {
      final project = await recordProject();
      final got = await runSpecstone(binary, [
        'get',
        'implementation:login',
        '--json',
      ], workingDirectory: project.path);
      expect(got.exitCode, 0, reason: '${got.stdout}\n${got.stderr}');
      final doc = (jsonDecode(got.stdout as String) as Map)['docs']! as List;
      expect((doc.single as Map)['path'], record);

      final context = await runSpecstone(binary, [
        'context',
        'implementation:login',
        '--for',
        'implement',
      ], workingDirectory: project.path);
      expect(
        context.exitCode,
        0,
        reason: '${context.stdout}\n${context.stderr}',
      );
      expect(context.stdout, contains('Login implementation'));
    });

    test(
      'set --field statuses writes the record under .specstone/records/',
      () async {
        final project = await recordProject();
        final bases = getDoc(project, 'implementation:login')['bases']! as Map;
        final base = (bases['fields']! as Map)['statuses']! as String;
        final (:runner, :out, :err) = writeRunner(
          project,
          console: FakeConsole(input: '["email_login:planned"]\n'),
        );
        expect(
          await runner.run([
            'set',
            'implementation:login@$base',
            '--field',
            'statuses',
          ]),
          0,
          reason: err.toString(),
        );
        final file = File(
          [
            project.path,
            '.specstone',
            'records',
            'f01_login',
            'IMPLEMENTATION.md',
          ].join(Platform.pathSeparator),
        );
        expect(file.readAsStringSync(), contains('email_login:planned'));
        expect(
          Directory('${project.path}/docs/.specstone').existsSync(),
          isFalse,
        );
      },
    );

    test('delete --dry-run lists the record by its DocPath', () async {
      final project = await recordProject();
      final run = await runSpecstone(binary, [
        'delete',
        'implementation:login',
        '--dry-run',
      ], workingDirectory: project.path);
      expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
      expect(run.stdout, contains(record));
      expect(run.stdout, isNot(contains('docs/$record')));
    });

    test('format reaches the record in a whole-tree run', () async {
      final project = await writeCheckProject(
        extra: {
          ...recordsRootTemplates,
          record: checkProjectFiles()[loginRecord]!.replaceFirst(
            '# Login implementation\n',
            '# Login implementation\n\n\n\nText.\n',
          ),
        },
      );
      final run = await runSpecstone(binary, [
        'format',
        '--check',
      ], workingDirectory: project.path);
      expect(run.exitCode, isNot(0), reason: '${run.stdout}\n${run.stderr}');
      expect(run.stdout, contains(record));
    });

    test('with two targets the record sits in its target folder after .specstone/records/', () async {
      const flutterRecord =
          '.specstone/records/flutter/f01_login/IMPLEMENTATION.md';
      final project = await writeTwinProject(
        extra: {
          ...recordsRootTemplates,
          flutterRecord: '---\nstatuses:\n  - "email_login:planned"\n---\n\n# Login implementation\n',
        },
      );
      final got = await runSpecstone(binary, [
        'get',
        'implementation:login',
        '--target',
        'flutter',
        '--json',
      ], workingDirectory: project.path);
      expect(got.exitCode, 0, reason: '${got.stdout}\n${got.stderr}');
      final docs = (jsonDecode(got.stdout as String) as Map)['docs']! as List;
      expect((docs.single as Map)['path'], flutterRecord);

      final misplaced = await writeTwinProject(
        extra: {
          ...recordsRootTemplates,
          '.specstone/records/f01_login/IMPLEMENTATION.md':
              '# Login implementation\n',
        },
      );
      final check = await runSpecstone(binary, [
        'check',
      ], workingDirectory: misplaced.path);
      expect(
        check.stdout,
        contains('.specstone/records/f01_login/IMPLEMENTATION.md: untyped_doc'),
      );
    });
  });

  group('verification matrix rows', () {
    const item = 'email_login/check_password';
    const testFile = 'app/test/login_test.dart';
    // The first row sits on file line 12, under the matrix header on line 10.
    const rows = [
      '- $item E01: `refuses a blank password`',
      '- $item E01 skipped: no clock on CI',
      'A paragraph in the section.',
    ];

    Future<Directory> matrixProject({String config = ''}) => writeCheckProject(
      extra: {
        '.specstone/config.yaml': '${shippedPinsConfig()}$config',
        loginRecord:
            "---\nstatuses:\n  - '$item:implemented'\ntests:\n  - '$item:$testFile'\n---\n\n"
            '# Login implementation\n\n## Verification matrix\n\n${rows.join('\n')}\n',
        testFile:
            "void main() {\n  test('refuses an empty password', () {});\n}\n",
      },
      // A stamp would add an `approved:` line and move every line below it.
      unstamped: {loginRecord},
    );

    test('check prints matrix findings on the record, each waiting for the Agent', () async {
      final project = await matrixProject(
        config: 'verification_coverage: edge_case\n',
      );

      final text = readRunner(project);
      expect(await text.runner.run(['check']), 1);
      expect(text.out.toString().split('\n').where((l) => l.contains(': matrix_')), [
        'implementation:login#verification_matrix: matrix_test_unresolved: refuses a blank password occurs in no test file of $item',
        'implementation:login#verification_matrix: matrix_skip_conflict: $item#E01 has a skip row beside another row; line 12 holds the other',
        'implementation:login#verification_matrix: matrix_row_malformed: ${rows[2]} is no matrix row; write "- <item> <edge case>: `<test name>`" or "- <item> <edge case> skipped: <reason>"',
      ]);

      final json = readRunner(project);
      expect(await json.runner.run(['check', '--json']), 1);
      final all =
          (jsonDecode(json.out.toString()) as Map<String, Object?>)['findings']!
              as List;
      final findings = [
        for (final f in all.cast<Map<String, Object?>>())
          if ((f['kind']! as String).startsWith('matrix_')) f,
      ];
      expect(
        [
          for (final f in findings) [f['kind'], f['line'], f['waitsFor']],
        ],
        [
          ['matrix_test_unresolved', 12, 'agent'],
          ['matrix_skip_conflict', 13, 'agent'],
          ['matrix_row_malformed', 14, 'agent'],
        ],
      );
      expect(
        [
          for (final f in findings)
            {
              for (final MapEntry(:key, :value) in f.entries)
                if (!const [
                  'kind',
                  'path',
                  'line',
                  'message',
                  'waitsFor',
                ].contains(key))
                  key: value,
            },
        ],
        [
          {'name': 'login', 'test': 'refuses a blank password', 'item': item},
          {'name': 'login', 'item': item, 'edgeCase': 'E01', 'first': 12},
          {'name': 'login', 'row': rows[2]},
        ],
      );
      expect({for (final f in findings) f['path']}, {loginRecord});
    });

    test('check on the requirement alone prints none of them', () async {
      final (:runner, :out, :err) = readRunner(await matrixProject());

      expect(await runner.run(['check', loginFr]), 0, reason: out.toString());
      expect(out.toString(), '0 findings\n');
    });

    group('a row tracked against its edge case', () {
      const edgeCase = '1. E01 — An empty password → refused.';
      const older = '3f9a1c0b7e2d';
      final current = fingerprintFor(edgeCase);

      Future<Directory> stampedProject({
        String fingerprint = ' $older',
        Map<String, String> extra = const {},
      }) => writeCheckProject(
        extra: {
          '.specstone/config.yaml':
              '${shippedPinsConfig()}verification_coverage: edge_case\n',
          loginRecord:
              "---\nstatuses:\n  - '$item:implemented'\ntests:\n  - '$item:$testFile'\n---\n\n"
              '# Login implementation\n\n## Verification matrix\n\n'
              '- $item E01: `refuses an empty password`$fingerprint\n',
          testFile:
              "void main() {\n  test('refuses an empty password', () {});\n}\n",
          ...extra,
        },
        unstamped: {loginRecord},
      );

      // The record's suspect and unconfirmed lines, each with the block lines
      // that follow it.
      List<String> suspectLines(String out) {
        final lines = <String>[];
        var isRecordFinding = false;
        for (final line in out.split('\n')) {
          if (!line.startsWith('    ')) {
            isRecordFinding =
                line.startsWith('implementation:login#verification_matrix: ') &&
                (line.contains(': suspect: ') ||
                    line.contains(': unconfirmed: '));
          }
          if (isRecordFinding) lines.add(line);
        }
        return lines;
      }

      test('a suspect row prints its block before its fingerprint', () async {
        final (:runner, :out, :err) = readRunner(await stampedProject());

        expect(await runner.run(['check']), 1, reason: out.toString());

        const message =
            '$item#E01 changed after it was confirmed, recorded $older; '
            'read E01 of fr:login/email_login/check_password below';
        expect(suspectLines(out.toString()), [
          'implementation:login#verification_matrix: suspect: $message',
          '    $edgeCase',
          '    fingerprint $current',
          '    run: specstone set implementation:login --stamp $item#E01=$current',
        ]);
        expect(suspectLines(out.toString()).first, isNot(endsWith('Owner)')));
      });
    });
  });

  test(
    'check reports a task ref left on a done feature and starts no git process',
    () async {
      const docPath = 'specs/f01_login/DOMAIN.md';
      final project = await writeCheckProject(
        unstamped: {'docs/$docPath'},
        extra: {
          'docs/$docPath':
              '---\ntasks:\n  - INV-4:ENG-42\n---\n\n# Login domain\n\n'
              '## Invariants\n\n- **INV-4** An email is unique.\n',
          loginRecord:
              "---\nstatuses:\n  - 'email_login:implemented'\n"
              "  - 'email_login/check_password:implemented'\n---\n\n"
              '# Login implementation\n',
        },
      );
      final shims = await Directory.systemTemp.createTemp(
        'specstone_git_shim_',
      );
      addTearDown(() => shims.delete(recursive: true));
      final marker = File('${shims.path}/git_was_spawned');
      final shim = File('${shims.path}/git')
        ..writeAsStringSync(
          '#!/bin/sh\necho spawned >> "${marker.path}"\nexit 1\n',
        );
      expect(Process.runSync('chmod', ['+x', shim.path]).exitCode, 0);

      final run = await runSpecstone(
        binary,
        ['check', '--json'],
        workingDirectory: project.path,
        environment: {'PATH': '${shims.path}:${Platform.environment['PATH']}'},
      );

      final findings =
          (jsonDecode(run.stdout as String) as Map)['findings']! as List;
      expect(
        [for (final f in findings) (f as Map)['kind']],
        contains('task_ref_leftover'),
        reason: '${run.stdout}\n${run.stderr}',
      );
      expect(marker.existsSync(), isFalse);
    },
    skip: Platform.isWindows ? 'the git shim is a POSIX script' : null,
  );

  group('mermaid parse through the built binary', () {
    final hasNode = _nodeStarts();
    final noNode = hasNode ? null : 'node is not on PATH';

    Future<ProcessResult> check(
      Directory project, {
      Map<String, String>? environment,
      bool json = false,
    }) => runSpecstone(
      binary,
      ['check', if (json) '--json'],
      workingDirectory: project.path,
      environment: environment,
    );

    test('a refused block is one finding at its error line, a block that parses gets none, and it exits 1', () async {
      final project = await writeCheckProject(extra: _architectureWith());

      final run = await check(project, json: true);

      expect(run.exitCode, 1, reason: '${run.stdout}\n${run.stderr}');
      final findings = [
        for (final f
            in (jsonDecode(run.stdout as String) as Map)['findings']! as List)
          if ((f as Map)['kind'] == 'diagram_parse_failed') f,
      ];
      expect(findings, hasLength(1), reason: '${run.stdout}');
      final finding = findings.single;
      expect(finding['path'], loginArchitecture);
      expect(finding['line'], _refusedDocLine);
      expect(finding['diagram'], 'sequence');
      expect(finding['waitsFor'], 'agent');
      expect(finding['message'], startsWith('Parse error on line 3:'));
    }, skip: noNode);

    test('a rerun with no Node on PATH reports the same finding from its stored row', () async {
      final project = await writeCheckProject(extra: _architectureWith());
      final first = await check(project);

      final rerun = await check(
        project,
        environment: await _environmentWithoutNode(),
      );

      expect(
        first.stdout,
        contains(
          'architecture:login#technical_diagram: diagram_parse_failed: Parse error on line 3:',
        ),
      );
      expect(rerun.exitCode, 1, reason: '${rerun.stdout}\n${rerun.stderr}');
      expect(rerun.stdout, first.stdout);
      expect(rerun.stderr, isEmpty);
    }, skip: noNode);

    test(
      'with no Node and no stored row the run warns and keeps its status',
      () async {
        final project = await writeCheckProject(extra: _architectureWith());
        final environment = await _environmentWithoutNode();

        final run = await check(project, environment: environment);

        expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
        expect(run.stdout, '0 findings\n');
        expect(run.stderr, '⚠️ WARNING: $_noNodeWarning\n');
      },
    );

    test('the warning run stores nothing, so the next run with Node parses the block', () async {
      final project = await writeCheckProject(extra: _architectureWith());
      await check(project, environment: await _environmentWithoutNode());

      final next = await check(project);

      expect(next.exitCode, 1, reason: '${next.stdout}\n${next.stderr}');
      expect(
        next.stdout,
        contains('architecture:login#technical_diagram: diagram_parse_failed:'),
      );
    }, skip: noNode);

    test(
      'a run whose parse results cannot be stored prints its findings and warns, with the usual exit status',
      skip: noNode ?? unreadablePathSkipReason(),
      () async {
        final project = await writeCheckProject(extra: _architectureWith());
        // A run with no Node builds the index and stores no parse result.
        await check(project, environment: await _environmentWithoutNode());
        final index = File('${project.path}/.specstone/index.sqlite');
        Process.runSync('chmod', ['444', index.path]);
        addTearDown(() => Process.runSync('chmod', ['644', index.path]));

        final run = await check(project);

        expect(run.exitCode, 1, reason: '${run.stdout}\n${run.stderr}');
        expect(
          run.stdout,
          contains(
            'architecture:login#technical_diagram: diagram_parse_failed: Parse error on line 3:',
          ),
        );
        expect(
          run.stderr,
          '⚠️ WARNING: Mermaid parse results not stored: index_not_writable\n',
        );
      },
    );

    test('a node that outlives the configured budget gives a timed-out finding at the fence, prints no skip warning, and exits 1', () async {
      final project = await writeCheckProject(
        extra: {
          ..._architectureWith(),
          '.specstone/config.yaml': _oneSecondBudgetConfig(),
        },
      );

      final run = await check(
        project,
        environment: await _environmentWithHangingNode(),
      );

      expect(run.exitCode, 1, reason: '${run.stdout}\n${run.stderr}');
      const message =
          'Mermaid parse timed out after 1 s; raise check.mermaid_parse_timeout_seconds in the project config';
      expect(
        RegExp(
          RegExp.escape(
            'architecture:login#technical_diagram: diagram_parse_timed_out: '
            '$message',
          ),
        ).allMatches(run.stdout as String),
        hasLength(2),
      );
      expect(run.stderr, isNot(contains('Mermaid parse skipped')));
    }, skip: Platform.isWindows ? 'the node shim is a POSIX script' : null);

    test('--json gives a timed-out finding its seconds key', () async {
      final project = await writeCheckProject(
        extra: {
          ..._architectureWith(),
          '.specstone/config.yaml': _oneSecondBudgetConfig(),
        },
      );

      final run = await check(
        project,
        environment: await _environmentWithHangingNode(),
        json: true,
      );

      expect(run.exitCode, 1, reason: '${run.stdout}\n${run.stderr}');
      final findings = [
        for (final f
            in (jsonDecode(run.stdout as String) as Map)['findings']! as List)
          if ((f as Map)['kind'] == 'diagram_parse_timed_out') f,
      ];
      expect(findings, isNotEmpty, reason: '${run.stdout}');
      for (final finding in findings) {
        expect(finding.keys.toList(), [
          'kind',
          'path',
          'name',
          'line',
          'message',
          'waitsFor',
          'seconds',
        ]);
        expect(finding['seconds'], 1);
      }
    }, skip: Platform.isWindows ? 'the node shim is a POSIX script' : null);

    test('--json carries the skip warning in warnings', () async {
      final project = await writeCheckProject(extra: _architectureWith());

      final run = await check(
        project,
        environment: await _environmentWithoutNode(),
        json: true,
      );

      expect(run.exitCode, 0, reason: '${run.stdout}\n${run.stderr}');
      final printed = jsonDecode(run.stdout as String) as Map;
      expect(printed['warnings'], [_noNodeWarning]);
      expect(printed['findings'], isEmpty);
    });
  });
}
