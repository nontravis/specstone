@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/check_report.dart';
import 'package:specstone_core/src/consistency_check/check_run.dart';
import 'package:specstone_core/src/consistency_check/code_fingerprint.dart';
import 'package:specstone_core/src/consistency_check/code_link_rules.dart';
import 'package:specstone_core/src/consistency_check/code_rules.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/consistency_check/implements_rule.dart';
import 'package:specstone_core/src/consistency_check/models/file_fingerprint.dart';
import 'package:specstone_core/src/document_writing/stamp_fingerprints.dart';
import 'package:specstone_core/src/index_query/code_bundle.dart'
    show coveringDocsOf;
import 'package:specstone_core/src/templates/code_target.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';
import '../../helpers/index_fixture.dart';
import '../../helpers/marketing.dart';
import '../../helpers/posix_modes.dart';
import '../../helpers/shipped_pins.dart';
import '../../helpers/skill_doc_fixture.dart';
import '../../helpers/target_fixture.dart';
import '../../helpers/temp_tree.dart';
import '../../helpers/write_fixture.dart';

const _recordPath = '.specstone/records/f01_login/IMPLEMENTATION.md';
const _flutterRecord = '.specstone/records/flutter/f01_login/IMPLEMENTATION.md';
const _jasprRecord = '.specstone/records/jaspr/f01_login/IMPLEMENTATION.md';
const _fr = 'email_login/check_password';
const _implemented = '$_fr:implemented';
const _login = 'app/lib/login.dart';
const _pointer = '$_login:checkPassword';
const _stale = '0123456789ab';
const _unreadable =
    'cannot read the file; implements Symbols in it are not checked';
const _unreadableLinks =
    'cannot read the file; the code links that reach it are not checked';

String _fingerprintOf(String text, String path) =>
    fileCodeFingerprint(utf8.encode(text), path: path);

/// Returns the fingerprint of a folder that lists [files], by path and text.
String _folderFingerprintOf(Map<String, String> files) =>
    folderCodeFingerprint([
      for (final MapEntry(:key, :value) in files.entries)
        FileFingerprint(path: key, fingerprint: _fingerprintOf(value, key)),
    ]);

final String _loginText = checkProjectFiles()[_login]!;
final String _loginFingerprint = _fingerprintOf(_loginText, _login);

/// Returns a record: `statuses`, `implements`, and `tests`, one quoted line
/// each, under a `draft: true` line when [isDraft].
String _record({
  List<String> statuses = const [_implemented],
  List<String> code = const [],
  List<String> tests = const [],
  bool isDraft = false,
}) {
  String list(String key, List<String> lines) => lines.isEmpty
      ? ''
      : "$key:\n${[for (final l in lines) "  - '$l'\n"].join()}";
  return '---\n${isDraft ? 'draft: true\n' : ''}${list('statuses', statuses)}'
      '${list('implements', code)}${list('tests', tests)}---\n\n# Record\n';
}

/// Returns the file line of the first line of [text] that holds [needle].
int _lineOf(String text, String needle) =>
    text.split('\n').indexWhere((line) => line.contains(needle)) + 1;

Future<Directory> _project(
  String record, {
  Map<String, String> extra = const {},
  Set<String> without = const {},
  Set<String> unfingerprinted = const {},
}) => writeCheckProject(
  extra: {_recordPath: record, ...extra},
  without: without,
  unstamped: {_recordPath},
  unfingerprinted: {_recordPath, ...unfingerprinted},
);

/// The check fixture with its code under `code/` and no record, plus the
/// skill doc covering [covers] as written and its skill file.
Future<Directory> _skillProject(List<String> covers) => writeCheckProject(
  extra: {
    '.specstone/config.yaml': '${skillPinsConfig()}code_root: code\n',
    'code/$_login': _loginText,
    ...skillDocFile(covers),
    skillFile: skillText,
  },
  without: {_login, _recordPath},
  unfingerprinted: {'docs/$skillDoc'},
);

/// The check fixture with no record, plus the agent doc covering [covers] as
/// written and its agent file.
Future<Directory> _agentProject(List<String> covers) => writeCheckProject(
  extra: {
    '.specstone/config.yaml': skillPinsConfig(),
    ...agentDocFile(covers),
    agentFile: agentText,
  },
  without: {_recordPath},
  unfingerprinted: {'docs/$agentDoc'},
);

/// The doc a covers test writes: a charter, which holds `covers` apart from
/// the record's `implements`.
const _coversDoc = 'specs/topics/login.md';

/// Returns the charter doc of the fixture covering [covers].
Map<String, String> _covering(String covers) => {
  'docs/$_coversDoc': '---\ncovers:\n$covers---\n\n# Login rules\n',
};

const _post = 'posts/launch.md';
const _postText = 'Launch day.\nSee the site.\n';

/// Returns the project of a `campaign` doc covering [covers], with no record
/// and the post file, pinning `prd-core` and `marketing`.
Future<Directory> _campaignProject(
  List<String> covers, {
  Set<String> unfingerprinted = const {},
}) => writeCheckProject(
  extra: {
    '.specstone/config.yaml': shippedPinsConfig(['prd-core', 'marketing']),
    'docs/$campaignDocPath': campaignDocText(covers),
    _post: _postText,
  },
  without: {_recordPath},
  unfingerprinted: unfingerprinted,
);

Future<CheckReport> _run(Directory project, {String? codeTarget}) async {
  final session = openSession(project);
  try {
    return await runCheck(session, codeTarget: codeTarget);
  } finally {
    session.close();
  }
}

List<Finding> _suspects(CheckReport report) =>
    _ofKind(report, FindingKind.codeSuspect);

List<Finding> _unconfirmed(CheckReport report) =>
    _ofKind(report, FindingKind.codeUnconfirmed);

List<Finding> _ofKind(CheckReport report, FindingKind kind) => [
  for (final f in report.findings)
    if (f.kind == kind) f,
];

/// Runs the rule alone on the doc at [docPath], keeping its context to read
/// what it read.
({CheckContext context, List<Finding> findings}) _checked(
  Directory project,
  String docPath,
) {
  final session = openSession(project);
  addTearDown(session.close);
  final context = CheckContext(session);
  final findings = checkCodeLinks(
    context,
    ImplementedWork(context, context.targets),
    session.index.at(docPath)!,
  ).toList();
  return (context: context, findings: findings);
}

void main() {
  group('a record entry', () {
    test('that records no fingerprint gives code_unconfirmed with the current '
        'fingerprint on its own key', () async {
      final record = _record(code: ['$_fr:$_pointer']);

      final report = await _run(await _project(record));
      final [finding] = _unconfirmed(report);

      expect(_suspects(report), isEmpty);
      expect(finding.path, _recordPath);
      expect(finding.line, _lineOf(record, _pointer));
      expect(finding.waitsFor, WaitsFor.agent);
      expect(finding.message, '$_login records no fingerprint');
      expect(finding.message, isNot(contains(_loginFingerprint)));
      expect(finding.keys, {
        'entry': '$_fr:$_pointer',
        'codePath': _login,
        'fingerprint': _loginFingerprint,
      });
      expect(finding.textLines, [
        'implementation:login: code_unconfirmed: ${finding.message}',
        '    fingerprint $_loginFingerprint',
        '    run: ${finding.run.single}',
      ]);
    });

    test(
      'that records its file fingerprint gives neither code finding',
      () async {
        final report = await _run(
          await _project(_record(code: ['$_fr:$_pointer $_loginFingerprint'])),
        );

        expect(_unconfirmed(report), isEmpty);
        expect(_suspects(report), isEmpty);
      },
    );

    test('that records no fingerprint waits for the agent in a draft record '
        'and an approved one', () async {
      for (final isDraft in [true, false]) {
        final [finding] = _unconfirmed(
          await _run(
            await _project(_record(code: ['$_fr:$_pointer'], isDraft: isDraft)),
          ),
        );

        expect(finding.waitsFor, WaitsFor.agent, reason: 'draft: $isDraft');
      }
    });

    test('whose file changed gives code_suspect with the current '
        'fingerprint on its own key', () async {
      final record = _record(code: ['$_fr:$_pointer $_stale']);
      final changed = '${_loginText}class Added {}\n';
      final project = await _project(
        record,
        extra: _covering(
          '  - app/lib/ ${_folderFingerprintOf({_login: changed})}\n',
        ),
      );
      File('${project.path}/$_login').writeAsStringSync(changed);
      final current = _fingerprintOf(changed, _login);

      final [finding] = _suspects(await _run(project));

      expect(finding.path, _recordPath);
      expect(finding.line, _lineOf(record, '$_pointer $_stale'));
      expect(finding.waitsFor, WaitsFor.agent);
      expect(
        finding.message,
        '$_login changed since its fingerprint $_stale was recorded',
      );
      expect(finding.message, isNot(contains(current)));
      expect(finding.keys, {
        'entry': '$_fr:$_pointer',
        'codePath': _login,
        'recorded': _stale,
        'fingerprint': current,
      });
      expect(finding.textLines, [
        'implementation:login: code_suspect: ${finding.message}',
        '    fingerprint $current',
        '    run: ${finding.run.single}',
      ]);
    });

    test('code_suspect names its code file from the project root', () async {
      final project = await _project(
        _record(code: ['$_fr:$_pointer $_stale']),
        extra: {
          '.specstone/config.yaml': '${shippedPinsConfig()}code_root: code\n',
          'code/$_login': _loginText,
        },
        without: {_login},
      );

      final finding = _suspects(await _run(project))
          .singleWhere((f) => f.keys['entry'] == '$_fr:$_pointer');

      expect(
        finding.message,
        'code/$_login changed since its fingerprint $_stale was recorded',
      );
      expect(finding.keys['codePath'], 'code/$_login');
      expect(finding.keys['entry'], '$_fr:$_pointer');
    });

    test('code_suspect ends with its --stamp run line', () async {
      final record = _record(code: ['$_fr:$_pointer $_stale']);
      final changed = '${_loginText}class Added {}\n';
      final project = await _project(
        record,
        extra: _covering(
          '  - app/lib/ ${_folderFingerprintOf({_login: changed})}\n',
        ),
      );
      File('${project.path}/$_login').writeAsStringSync(changed);
      final current = _fingerprintOf(changed, _login);

      final [finding] = _suspects(await _run(project));

      final command =
          'specstone set implementation:${finding.name} '
          '--stamp $_fr:$_pointer=$current';
      expect(finding.run, [command]);
      expect(finding.textLines.last, '    run: $command');
      expect(finding.message, isNot(contains('run')));
    });

    test(
      'code_suspect run line is accepted by set --stamp as printed',
      () async {
        final record = _record(code: ['$_fr:$_pointer $_stale']);
        final changed = '${_loginText}class Added {}\n';
        final project = await _project(
          record,
          extra: _covering(
            '  - app/lib/ ${_folderFingerprintOf({_login: changed})}\n',
          ),
        );
        File('${project.path}/$_login').writeAsStringSync(changed);
        final [finding] = _suspects(await _run(project));
        final stamp = finding.run.single.split(' --stamp ').last;

        final answer = writeIn(
          project,
          (session) => answerStamp(
            session,
            StampRequest.parse('implementation:${finding.name}', [stamp]),
          ),
        );

        expect(answer.json.keys, {'docs'});
      },
    );

    test('whose file was checked out with CRLF line ends gives no '
        'finding', () async {
      final project = await _project(
        _record(code: ['$_fr:$_pointer $_loginFingerprint']),
      );
      File('${project.path}/$_login')
          .writeAsStringSync(_loginText.replaceAll('\n', '\r\n'));

      expect(_suspects(await _run(project)), isEmpty);
    });

    test('reads its state the same in a draft record and an approved '
        'one', () async {
      for (final isDraft in [true, false]) {
        final report = await _run(
          await _project(
            _record(code: ['$_fr:$_pointer $_stale'], isDraft: isDraft),
          ),
        );

        expect(_suspects(report), hasLength(1), reason: 'draft: $isDraft');
      }
    });

    test('naming a file another entry names reads it once, and each entry '
        'takes its own state', () async {
      final record = _record(
        code: [
          '$_fr:$_pointer $_loginFingerprint',
          '$_fr:$_login:SignInPage $_stale',
        ],
      );
      final (:context, :findings) = _checked(
        await _project(record),
        _recordPath,
      );

      expect(context.codeFilesRead, 1);
      expect(
        [for (final f in findings) f.line],
        [_lineOf(record, 'SignInPage')],
      );
    });

    test('whose file is gone gives implements_path_unresolved alone', () async {
      final report = await _run(
        await _project(
          _record(code: ['$_fr:app/lib/gone.dart:Gone $_stale']),
          without: const {_login},
        ),
      );

      expect(_suspects(report), isEmpty);
      expect([
        for (final f in report.findings)
          if (f.kind == FindingKind.implementsPathUnresolved) f,
      ], hasLength(1));
    });

    test('ending in a token that is no fingerprint records none and '
        'reads nothing', () async {
      final record = _record(
        code: [
          '$_fr:$_login 9A1C03BE55D2',
          '$_fr:$_login 9a1c03be55d',
          '$_fr:$_login 9a1c03be55d22',
        ],
      );
      final project = await _project(record);
      final (:context, :findings) = _checked(project, _recordPath);

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 0);
      expect([
        for (final f in (await _run(project)).findings)
          if (f.kind == FindingKind.implementsPathUnresolved) f,
      ], hasLength(3));
    });

    test('a Symbol entry or a covers entry ending in an 11- or 13-character'
        ' token is reported, never clean', () async {
      const elevenHex = '9a1c03be55d';
      const thirteenHex = '9a1c03be55d22';
      final record = _record(
        code: ['$_fr:$_pointer $elevenHex', '$_fr:$_pointer $thirteenHex'],
      );
      final project = await _project(
        record,
        extra: _covering(
          '  - app/lib/ $elevenHex\n  - app/lib/ $thirteenHex\n',
        ),
        unfingerprinted: {'docs/$_coversDoc'},
      );

      final report = await _run(project);

      expect(
        _ofKind(
          report,
          FindingKind.implementsSymbolUnresolved,
        ).map((f) => f.line),
        [_lineOf(record, elevenHex), _lineOf(record, thirteenHex)],
      );
      expect(
        _ofKind(report, FindingKind.coversPathMissing).map((f) => f.path),
        [_coversDoc, _coversDoc],
      );
      expect(_suspects(report), isEmpty);
    });

    test('written with a ./ prefix shares its one read with the Symbol '
        'rule', () async {
      final project = await _project(
        _record(
          code: [
            '$_fr:./$_pointer $_loginFingerprint',
            '$_fr:$_login:SignInPage $_loginFingerprint',
          ],
        ),
      );
      final session = openSession(project);
      addTearDown(session.close);
      final context = CheckContext(session);
      final record = session.index.at(_recordPath)!;

      checkImplements(context, record).toList();
      File('${project.path}/$_login').writeAsStringSync('class SignInPage {}');
      final findings = checkCodeLinks(
        context,
        ImplementedWork(context, context.targets),
        record,
      ).toList();

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 1);
    });

    test('of a skipped item reads nothing', () async {
      final (:context, :findings) = _checked(
        await _project(
          _record(
            statuses: ['$_fr:skipped:not needed'],
            code: ['$_fr:$_login $_stale'],
          ),
        ),
        _recordPath,
      );

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 0);
    });

    test('in a tests line is no code link', () async {
      final report = await _run(
        await _project(
          _record(
            code: ['$_fr:$_pointer $_loginFingerprint'],
            tests: ['$_fr:$_login:a_test $_stale'],
          ),
        ),
      );

      expect(_suspects(report), isEmpty);
    });
  });

  group('a planned entry', () {
    test('naming a file not written yet reads nothing', () async {
      final (:context, :findings) = _checked(
        await _project(
          _record(
            statuses: ['$_fr:planned'],
            code: ['$_fr:app/lib/toast.dart:showToast $_stale'],
          ),
        ),
        _recordPath,
      );

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 0);
    });

    test('naming a folder reads nothing', () async {
      final (:context, :findings) = _checked(
        await _project(
          _record(statuses: ['$_fr:planned'], code: ['$_fr:app/lib/ $_stale']),
        ),
        _recordPath,
      );

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 0);
    });

    test('whose file exists reads it and records no fingerprint gives '
        'code_unconfirmed and no code_suspect', () async {
      final record = _record(
        statuses: ['$_fr:planned'],
        code: ['$_fr:$_login:resetPassword'],
      );
      final (:context, :findings) = _checked(
        await _project(record),
        _recordPath,
      );

      expect(context.codeFilesRead, 1);
      expect(
        [for (final f in findings) (f.kind, f.line, f.keys['fingerprint'])],
        [
          (
            FindingKind.codeUnconfirmed,
            _lineOf(record, 'resetPassword'),
            _loginFingerprint,
          ),
        ],
      );
    });

    test('whose file exists and whose Symbol is not added yet gives '
        'code_unconfirmed alone', () async {
      final report = await _run(
        await _project(
          _record(
            statuses: ['$_fr:planned'],
            code: ['$_fr:$_login:resetPassword'],
          ),
        ),
      );

      expect(_unconfirmed(report), hasLength(1));
      expect(_ofKind(report, FindingKind.implementsPathUnresolved), isEmpty);
      expect(_ofKind(report, FindingKind.implementsSymbolUnresolved), isEmpty);
    });

    test('whose file exists and records a stale fingerprint gives '
        'code_suspect', () async {
      final record = _record(
        statuses: ['$_fr:planned'],
        code: ['$_fr:$_login:resetPassword $_stale'],
      );
      final (:context, :findings) = _checked(
        await _project(record),
        _recordPath,
      );

      expect(context.codeFilesRead, 1);
      expect(
        [for (final f in findings) (f.kind, f.line)],
        [(FindingKind.codeSuspect, _lineOf(record, 'resetPassword'))],
      );
    });
  });

  group('a covers entry', () {
    final folderFingerprint = _folderFingerprintOf({_login: _loginText});

    test("that records its folder's fingerprint gives no finding", () async {
      final report = await _run(
        await writeCheckProject(
          extra: _covering('  - app/lib/ $folderFingerprint\n'),
        ),
      );

      expect(_suspects(report), isEmpty);
    });

    test('whose folder file gained a comment-only edit gives no '
        'code_suspect, an end-of-line comment edit one', () async {
      final project = await writeCheckProject(
        extra: _covering('  - app/lib/ $folderFingerprint\n'),
      );
      final file = File('${project.path}/$_login')
        ..writeAsStringSync('// note\n\n$_loginText// more\n');
      expect(_suspects(await _run(project)), isEmpty);

      file.writeAsStringSync('${_loginText.trimRight()} // x\n');
      expect(_suspects(await _run(project)), isNotEmpty);
    });

    test('whose folder gained, lost, or renamed a file gives '
        'code_suspect', () async {
      final recorded = _folderFingerprintOf({
        _login: _loginText,
        'app/lib/b.dart': 'b\n',
      });
      final cases = {
        'added': (folderFingerprint, {'app/lib/b.dart': 'b\n'}),
        'lost': (recorded, const <String, String>{}),
        'renamed': (recorded, {'app/lib/c.dart': 'b\n'}),
      };
      for (final MapEntry(key: name, value: (fingerprint, files))
          in cases.entries) {
        final report = await _run(
          await writeCheckProject(
            extra: {..._covering('  - app/lib/ $fingerprint\n'), ...files},
          ),
        );

        expect(_suspects(report), hasLength(1), reason: name);
      }
    });

    // D14
    test('a folder covers entry fingerprints no ignored file, so its '
        'fingerprint changes once', () async {
      final recorded = _folderFingerprintOf({
        'app/lib/b.dart': 'b\n',
        _login: _loginText,
      });
      final project = await writeCheckProject(
        extra: {
          ..._covering('  - app/lib/ $recorded\n'),
          'app/lib/b.dart': 'b\n',
        },
        unfingerprinted: {loginRecord},
      );
      expect(_suspects(await _run(project)), isEmpty);

      File('${project.path}/app/lib/.gitignore').writeAsStringSync('b.dart\n');
      final suspects = _suspects(await _run(project));

      expect(suspects, hasLength(1));
      expect(suspects.single.keys['fingerprint'], folderFingerprint);
    });

    test('reads a file that is not UTF-8 over its raw bytes', () async {
      const bytes = [0x89, 0x50, 0x4E, 0x47, 0x00, 0xFF];
      final recorded = folderCodeFingerprint([
        FileFingerprint(path: _login, fingerprint: _loginFingerprint),
        FileFingerprint(
          path: 'app/lib/logo.png',
          fingerprint: fileCodeFingerprint(bytes, path: 'app/lib/logo.png'),
        ),
      ]);
      // The record's own covers entry was stamped before the logo existed.
      final project = await writeCheckProject(
        extra: {
          ..._covering('  - app/lib/ $recorded\n'),
          ...doc(loginRecord, 'covers:\n  - app/lib/\n', ''),
        },
      );
      final logo = File('${project.path}/app/lib/logo.png')
        ..writeAsBytesSync(bytes);

      expect(_suspects(await _run(project)), isEmpty);

      logo.writeAsBytesSync([...bytes.take(5), 0xFE]);

      expect(_suspects(await _run(project)), hasLength(1));
    });

    test('that names a file reads it as a file', () async {
      final report = await _run(
        await writeCheckProject(
          extra: _covering('  - $_login $_loginFingerprint\n'),
        ),
      );

      expect(_suspects(report), isEmpty);
    });

    test('reads its state the same in a draft doc and an approved '
        'one', () async {
      final covers = _covering('  - app/lib/ $_stale\n');
      final draft = {
        'docs/$_coversDoc': covers['docs/$_coversDoc']!.replaceFirst(
          'covers:',
          'draft: true\ncovers:',
        ),
      };
      for (final extra in [covers, draft]) {
        final report = await _run(await writeCheckProject(extra: extra));

        expect(_suspects(report), hasLength(1));
        expect(_suspects(report).single.keys['entry'], 'app/lib/');
        expect(_suspects(report).single.keys['codePath'], 'app/lib/');
        expect(_suspects(report).single.keys['recorded'], _stale);
        expect(_suspects(report).single.keys['fingerprint'], folderFingerprint);
      }
    });

    test('that records no fingerprint gives code_unconfirmed with the folder '
        'fingerprint', () async {
      final report = await _run(
        await _project(
          _record(code: ['$_fr:$_pointer $_loginFingerprint']),
          extra: _covering('  - app/lib/\n'),
          unfingerprinted: {'docs/$_coversDoc'},
        ),
      );
      final [finding] = _unconfirmed(report);

      expect(_suspects(report), isEmpty);
      expect(finding.path, _coversDoc);
      expect(finding.waitsFor, WaitsFor.agent);
      expect(finding.message, 'app/lib/ records no fingerprint');
      expect(finding.keys, {
        'entry': 'app/lib/',
        'codePath': 'app/lib/',
        'fingerprint': folderFingerprint,
      });
      expect(
        finding.textLines[finding.textLines.length - 2],
        '    fingerprint $folderFingerprint',
      );
    });

    test(
      'an empty entry that records a fingerprint gives no code_suspect',
      () async {
        final report = await _run(
          await writeCheckProject(extra: _covering('  - ./ $_stale\n')),
        );

        expect(_suspects(report), isEmpty);
        expect(_unconfirmed(report), isEmpty);
        expect(_ofKind(report, FindingKind.coversEntryEmpty), hasLength(1));
      },
    );

    test('that records no fingerprint and names a missing path gives '
        'covers_path_missing alone', () async {
      final report = await _run(
        await _project(
          _record(code: ['$_fr:$_pointer $_loginFingerprint']),
          extra: _covering('  - app/lib/gone/\n'),
          unfingerprinted: {'docs/$_coversDoc'},
        ),
      );

      expect(_unconfirmed(report), isEmpty);
      expect(_ofKind(report, FindingKind.coversPathMissing), hasLength(1));
    });

    test('of a target with no implemented entry yet reads nothing', () async {
      final project = await writeCheckProject(
        extra: {
          ..._covering('  - app/lib/ $_stale\n'),
          _recordPath: _record(
            statuses: ['email_login:planned', '$_fr:planned'],
          ),
        },
        unstamped: {_recordPath},
      );
      final (:context, :findings) = _checked(project, _coversDoc);

      expect(findings, isEmpty);
      expect(context.codeFilesRead, 0);
    });

    test(
      'over a folder with an unreadable file takes no state and states '
      "its warning, and the doc's other entries take theirs",
      skip: unreadablePathSkipReason(),
      () async {
        final project = await writeCheckProject(
          extra: {
            ..._covering('  - app/lib/locked/ $_stale\n  - $_login $_stale\n'),
            'app/lib/locked/x.dart': 'x\n',
          },
        );
        final path = '${project.path}/app/lib/locked/x.dart';
        Process.runSync('chmod', ['000', path]);
        addTearDown(() => Process.runSync('chmod', ['644', path]));

        final report = await _run(project);

        expect(
          [for (final f in _suspects(report)) f.keys['codePath']],
          [_login],
        );
        expect(report.warnings.where((w) => w.contains('locked/x.dart')), [
          'app/lib/locked/x.dart: $_unreadableLinks',
          'app/lib/locked/x.dart: cannot read the file; doc names in it are not checked',
        ]);
      },
    );
  });

  group('a campaign covers entry', () {
    final postFingerprint = _fingerprintOf(_postText, _post);

    test('whose file changed after its fingerprint gives code_suspect with '
        'its path as written, in a project with no record', () async {
      final report = await _run(await _campaignProject(['$_post $_stale']));
      final [finding] = _suspects(report);

      expect(finding.path, campaignDocPath);
      expect(finding.keys, {
        'entry': _post,
        'codePath': _post,
        'recorded': _stale,
        'fingerprint': postFingerprint,
      });
    });

    test('a post that records no fingerprint gives code_unconfirmed with its '
        'own, in a project with no record', () async {
      final report = await _run(
        await _campaignProject(
          [_post],
          unfingerprinted: {'docs/$campaignDocPath'},
        ),
      );
      final [finding] = _unconfirmed(report);

      expect(finding.path, campaignDocPath);
      expect(finding.keys, {
        'entry': _post,
        'codePath': _post,
        'fingerprint': postFingerprint,
      });
    });

    test('whose file was checked out with CRLF line ends gives no '
        'finding', () async {
      final project = await _campaignProject(['$_post $postFingerprint']);
      File('${project.path}/$_post')
          .writeAsStringSync(_postText.replaceAll('\n', '\r\n'));

      final report = await _run(project);

      expect(_suspects(report), isEmpty);
      expect(_unconfirmed(report), isEmpty);
    });
  });

  group('a project architecture covers entry', () {
    const architecture = 'specs/ARCHITECTURE.md';
    const tool = 'tool/build.dart';
    const toolText = 'void main() {}\n';

    Future<Directory> project(String entry) => writeCheckProject(
      extra: {
        'docs/$architecture':
            '---\ncovers:\n  - $entry\n---\n\n# Login demo architecture\n',
        tool: toolText,
      },
      without: {_recordPath},
      unstamped: {'docs/$architecture'},
      unfingerprinted: {'docs/$architecture'},
    );

    test('whose code changed after its fingerprint gives code_suspect with '
        'its path from the project root', () async {
      final report = await _run(await project('$tool $_stale'));
      final [finding] = _suspects(report);

      expect(finding.path, architecture);
      expect(finding.keys, {
        'entry': tool,
        'codePath': tool,
        'recorded': _stale,
        'fingerprint': _fingerprintOf(toolText, tool),
      });
    });
  });

  group('a root: project covers entry', () {
    final skillFingerprint = _fingerprintOf(skillText, skillFile);

    test('whose skill file changed after its fingerprint gives code_suspect '
        'with its path from the project root, in a project with no '
        'record', () async {
      final report = await _run(await _skillProject(['$skillFile $_stale']));
      final [finding] = _suspects(report);

      expect(finding.path, skillDoc);
      expect(finding.keys, {
        'entry': skillFile,
        'codePath': skillFile,
        'recorded': _stale,
        'fingerprint': skillFingerprint,
      });
    });

    test(
      'an agent file changed after its fingerprint gives code_suspect',
      () async {
        final report = await _run(await _agentProject(['$agentFile $_stale']));
        final [finding] = _suspects(report);

        expect(finding.path, agentDoc);
        expect(finding.keys, {
          'entry': agentFile,
          'codePath': agentFile,
          'recorded': _stale,
          'fingerprint': _fingerprintOf(agentText, agentFile),
        });
      },
    );

    test('that records no fingerprint gives code_unconfirmed in a project '
        'with no record', () async {
      final report = await _run(await _skillProject([skillFile]));
      final [finding] = _unconfirmed(report);

      expect(finding.path, skillDoc);
      expect(finding.keys, {
        'entry': skillFile,
        'codePath': skillFile,
        'fingerprint': skillFingerprint,
      });
    });

    test('is read in a run one code target limits', () async {
      final project = await writeTwinProject(
        extra: {
          '.specstone/config.yaml':
              '${skillPinsConfig()}targets:\n'
              '  flutter:\n    code_root: flutter_ws\n'
              '  jaspr:\n    code_root: jaspr_ws\n',
          ...skillDocFile(['$skillFile $_stale']),
          skillFile: skillText,
        },
      );

      for (final target in ['flutter', 'jaspr']) {
        final report = await _run(project, codeTarget: target);
        expect(
          [
            for (final f in _suspects(report))
              '${f.path}: ${f.keys['codePath']}',
          ],
          ['$skillDoc: $skillFile'],
          reason: target,
        );
      }
    });

    test('of a project doc type naming a folder hashes each file by its path '
        'from the project root', () async {
      const tool = 'tools/run.sh';
      const toolText = 'echo run\n';
      final project = await writeCheckProject(
        extra: {
          '.specstone/config.yaml': '${shippedPinsConfig()}code_root: code\n',
          'code/$_login': _loginText,
          '.specstone/templates/toolset.yaml':
              'id: toolset\ndescription: Tools.\npath: ops/{slug}.md\n'
              'fields:\n  - id: covers\n    type: output_ref\n'
              '    list: true\n    pointer: prefix\n    root: project\n',
          'docs/ops/build.md':
              '---\ncovers:\n  - tools/ $_stale\n---\n\n# Build\n',
          tool: toolText,
        },
        without: {_login},
      );

      final [finding] = _suspects(await _run(project));

      expect(
        (finding.path, finding.keys['entry'], finding.keys['fingerprint']),
        ('ops/build.md', 'tools/', _folderFingerprintOf({tool: toolText})),
      );
    });

    test('of a project doc type with an output_ref field and no root hashes '
        'each file by its path from the code root', () async {
      const tool = 'tools/run.sh';
      const toolText = 'echo run\n';
      final project = await writeCheckProject(
        extra: {
          '.specstone/config.yaml': '${shippedPinsConfig()}code_root: code\n',
          'code/$tool': toolText,
          '.specstone/templates/toolset.yaml':
              'id: toolset\ndescription: Tools.\npath: ops/{slug}.md\n'
              'fields:\n  - id: covers\n    type: output_ref\n'
              '    list: true\n    pointer: prefix\n',
          'docs/ops/build.md':
              '---\ncovers:\n  - tools/ $_stale\n---\n\n# Build\n',
        },
        without: {_login},
      );

      final [finding] = _suspects(await _run(project));

      expect(
        (finding.path, finding.keys['entry'], finding.keys['fingerprint']),
        ('ops/build.md', 'tools/', _folderFingerprintOf({tool: toolText})),
      );
    });

    test(
      'whose file cannot be read takes no state and states the warning '
      'with its path from the project root',
      skip: unreadablePathSkipReason(),
      () async {
        final project = await _skillProject(['$skillFile $_stale']);
        final path = '${project.path}/$skillFile';
        Process.runSync('chmod', ['000', path]);
        addTearDown(() => Process.runSync('chmod', ['644', path]));

        final report = await _run(project);

        expect(_suspects(report), isEmpty);
        expect(report.warnings, contains('$skillFile: $_unreadableLinks'));
      },
    );
  });

  test(
    'a folder that cannot be listed takes no state and gives one warning, '
    'whether the covers scan, the fingerprint read, or both list it',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await writeCheckProject(
        extra: {
          ..._covering('  - app/lib/ $_stale\n  - app/lib/sealed/ $_stale\n'),
          'app/lib/sealed/a.dart': 'a\n',
        },
      );
      final path = '${project.path}/app/lib/sealed';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['755', path]));

      const warning =
          'app/lib/sealed: cannot list the folder; files under it are not '
          'checked for covers or fingerprints';

      final report = await _run(project);

      expect(_suspects(report), isEmpty);
      expect(
        report.warnings.where(
          (w) =>
              w.startsWith('app/lib/sealed: cannot') &&
              !w.contains('doc names'),
        ),
        [warning],
      );
    },
  );

  test(
    'an unreadable file of a record entry gives the warning and no '
    'finding',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await _project(_record(code: ['$_fr:$_pointer $_stale']));
      final path = '${project.path}/$_login';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['644', path]));

      final report = await _run(project);

      expect(_suspects(report), isEmpty);
      expect(report.warnings, contains('$_login: $_unreadable'));
    },
  );

  test(
    'an unreadable file that a covers entry and a record entry with a Symbol '
    'both reach gives the Symbols warning once',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await _project(
        _record(code: ['$_fr:$_pointer $_stale']),
        extra: _covering('  - app/lib/ $_stale\n'),
      );
      final path = '${project.path}/$_login';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['644', path]));

      final report = await _run(project);

      expect(report.warnings.where((w) => w.startsWith('$_login: cannot')), [
        '$_login: $_unreadable',
        '$_login: cannot read the file; doc names in it are not checked',
      ]);
    },
  );

  test(
    'an unreadable file only a covers entry reaches gives the code-link '
    'warning',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await _project(
        _record(),
        extra: _covering('  - $_login $_stale\n'),
      );
      final path = '${project.path}/$_login';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['644', path]));

      final report = await _run(project);

      expect(report.warnings.where((w) => w.startsWith('$_login: cannot')), [
        '$_login: $_unreadableLinks',
        '$_login: cannot read the file; doc names in it are not checked',
      ]);
    },
  );

  test(
    'an unreadable file a code-root and a root: project covers entry both '
    'reach, the code root at the project root, gives the warning once',
    skip: unreadablePathSkipReason(),
    () async {
      final project = await _project(
        _record(),
        extra: {
          '.specstone/config.yaml': skillPinsConfig(),
          ..._covering('  - $_login $_stale\n'),
          ...skillDocFile(['$_login $_stale']),
        },
      );
      final path = '${project.path}/$_login';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['644', path]));

      final report = await _run(project);

      expect(report.warnings.where((w) => w.startsWith('$_login: cannot')), [
        '$_login: $_unreadableLinks',
        '$_login: cannot read the file; doc names in it are not checked',
      ]);
    },
  );

  group('CheckContext.codeBytesOf with a folder at the file path', () {
    Future<(CheckContext, CodeTarget)> contextWithFolders() async {
      final session = openSession(await writeTwinProject());
      addTearDown(session.close);
      for (final root in ['flutter_ws', 'jaspr_ws']) {
        Directory.fromUri(
          session.project.projectRoot.uri.resolve('$root/app/sealed.dart/'),
        ).createSync(recursive: true);
      }
      final context = CheckContext(session);
      return (context, context.targets.first);
    }

    test('states the code-link warning once per target and file, the target '
        'first', () async {
      final (context, flutter) = await contextWithFolders();
      final jaspr = context.targets.last;

      expect(
        context.codeBytesOf(
          flutter,
          'app/sealed.dart',
          reason: CodeRead.codeLink,
        ),
        isNull,
      );
      expect(
        context.codeBytesOf(
          flutter,
          './app/sealed.dart',
          reason: CodeRead.codeLink,
        ),
        isNull,
      );
      expect(
        context.codeBytesOf(
          jaspr,
          'app/sealed.dart',
          reason: CodeRead.codeLink,
        ),
        isNull,
      );

      expect(context.unstatedWarnings, [
        'flutter: flutter_ws/app/sealed.dart: $_unreadableLinks',
        'jaspr: jaspr_ws/app/sealed.dart: $_unreadableLinks',
      ]);
    });

    test('lets the Symbols reason win in either read order', () async {
      final (context, flutter) = await contextWithFolders();
      final jaspr = context.targets.last;

      context
        ..codeBytesOf(flutter, 'app/sealed.dart', reason: CodeRead.codeLink)
        ..codeBytesOf(flutter, 'app/sealed.dart', reason: CodeRead.symbols)
        ..codeBytesOf(jaspr, 'app/sealed.dart', reason: CodeRead.symbols)
        ..codeBytesOf(jaspr, 'app/sealed.dart', reason: CodeRead.codeLink);

      expect(context.unstatedWarnings, [
        'flutter: flutter_ws/app/sealed.dart: $_unreadable',
        'jaspr: jaspr_ws/app/sealed.dart: $_unreadable',
      ]);
    });
  });

  test('each code target compares its own file, and a target limits the '
      'run to its own records', () async {
    final project = await writeTwinProject();
    final flutterText = File('${project.path}/flutter_ws/$_login')
        .readAsStringSync();
    final record = _record(
      code: ['$_fr:$_pointer ${_fingerprintOf(flutterText, _login)}'],
    );
    for (final path in [_flutterRecord, _jasprRecord]) {
      File('${project.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(record);
    }

    final report = await _run(project);

    expect([for (final f in _suspects(report)) f.path], [_jasprRecord]);
    expect(_suspects(await _run(project, codeTarget: 'flutter')), isEmpty);
    expect(_suspects(await _run(project, codeTarget: 'jaspr')), hasLength(1));
  });

  test("with nested code roots a parent's covers folder leaves out the "
      "child root's files", () async {
    const parentFile = 'lib/a.dart';
    final project = await writeTwinProject(
      extra: {
        '.specstone/config.yaml':
            '${shippedPinsConfig()}targets:\n'
            '  flutter:\n    code_root: ws\n'
            '  jaspr:\n    code_root: ws/lib/web\n',
        'ws/$parentFile': 'a\n',
        'ws/lib/web/b.dart': 'b\n',
      },
      without: {'flutter_ws/app/lib/login.dart', 'jaspr_ws/app/lib/login.dart'},
    );
    final fingerprint = _folderFingerprintOf({parentFile: 'a\n'});
    File('${project.path}/$_flutterRecord').writeAsStringSync(
      "---\nstatuses:\n  - '$_implemented'\n"
      'covers:\n  - lib/ $fingerprint\n---\n\n# Record\n',
    );
    List<String> flutterSuspects(CheckReport report) => [
      for (final f in _suspects(report))
        if (f.path == _flutterRecord) f.path,
    ];

    expect(flutterSuspects(await _run(project)), isEmpty);

    File('${project.path}/ws/$parentFile').writeAsStringSync('a2\n');
    expect(flutterSuspects(await _run(project)), [_flutterRecord]);
  });

  group('currentCodeFingerprint', () {
    test('hashes each file by the given file hash, the current rule by '
        'default', () async {
      final root = await writeTree({
        'lib/a.dart': '// note\nint a;\n',
        'lib/b.dart': 'int b;\n',
      });
      List<int>? bytesOf(String file) =>
          File('${root.path}/$file').readAsBytesSync();
      String? fingerprint({String Function(List<int>, String)? fileHash}) =>
          fileHash == null
          ? currentCodeFingerprint(
              'lib/',
              codeRoot: root,
              nestedRoots: const [],
              bytesOf: bytesOf,
              onUnlistable: (_) {},
            )
          : currentCodeFingerprint(
              'lib/',
              codeRoot: root,
              nestedRoots: const [],
              bytesOf: bytesOf,
              onUnlistable: (_) {},
              fileHash: fileHash,
            );
      String of(String text, String path) =>
          fileCodeFingerprint(utf8.encode(text), path: path);

      expect(
        fingerprint(),
        folderCodeFingerprint([
          FileFingerprint(
            path: 'lib/a.dart',
            fingerprint: of('int a;\n', 'lib/a.dart'),
          ),
          FileFingerprint(
            path: 'lib/b.dart',
            fingerprint: of('int b;\n', 'lib/b.dart'),
          ),
        ]),
      );
      expect(
        fingerprint(fileHash: (_, _) => 'aaaaaaaaaaaa'),
        folderCodeFingerprint(const [
          FileFingerprint(path: 'lib/a.dart', fingerprint: 'aaaaaaaaaaaa'),
          FileFingerprint(path: 'lib/b.dart', fingerprint: 'aaaaaaaaaaaa'),
        ]),
      );
    });
  });

  // D9
  group('a covers entry written in NFC over an NFD file', () {
    const written = 'app/lib/caf\u{E9}.dart';
    const onDisk = 'app/lib/cafe\u{301}.dart';

    Future<Directory> project() => writeCheckProject(
      extra: {
        ...doc(loginRecord, '  - app/lib/\n', '  - $written\n'),
        onDisk: 'class Cafe {}\n',
      },
    );

    CodeLink linkOf(Directory root) {
      final session = openSession(root);
      addTearDown(session.close);
      final context = CheckContext(session);
      final doc = session.index.at(loginRecord)!;
      return codeLinksOf(
        context.index.statusTree,
        ImplementedWork(context, context.targets),
        doc,
        type: context.typeOf(doc)!,
        projectRoot: context.projectRoot,
        codeRootOf: context.codeRootOf,
        linesOf: () => context.linesOf(doc),
        exactPaths: context.exactPaths,
      ).singleWhere((link) => link.path == written);
    }

    test('keeps the written path and reads the disk spelling', () async {
      final link = linkOf(await project());

      expect(link.path, written);
      expect(link.diskPath, onDisk);
      expect(link.readPath, onDisk);
    });

    test('is covered by its own doc, and its finding shows the written '
        'path', () async {
      final root = await project();
      final link = linkOf(root);
      final session = openSession(root);
      addTearDown(session.close);

      expect(
        coveringDocsOf(session.index, link).map((d) => d.docPath),
        contains(loginRecord),
      );
      final unconfirmed = _unconfirmed(await _run(root));
      expect(unconfirmed.map((f) => f.keys['codePath']), contains(written));
    });
  });

  // D9
  group('a covers folder written in NFC over an NFD folder', () {
    const written = 'app/lib/caf\u{E9}/';
    const onDiskFile = 'app/lib/cafe\u{301}/menu.dart';
    const text = 'class Menu {}\n';

    test('is fingerprinted by the disk spelling', () async {
      final recorded = _folderFingerprintOf({onDiskFile: text});
      final report = await _run(
        await writeCheckProject(
          extra: {
            ...doc(loginRecord, '  - app/lib/\n', '  - $written $recorded\n'),
            onDiskFile: text,
          },
        ),
      );

      expect(
        [
          ..._suspects(report),
          ..._unconfirmed(report),
        ].where((f) => f.keys['codePath'] == written),
        isEmpty,
      );
      expect(report.warnings, isEmpty);
    });
  });

  // D9
  group('an unreadable NFD file named in NFC', () {
    const written = 'app/lib/caf\u{E9}.dart';
    const onDisk = 'app/lib/cafe\u{301}.dart';

    Future<CheckReport> runUnreadable(Directory project) async {
      final path = '${project.path}/$onDisk';
      Process.runSync('chmod', ['000', path]);
      addTearDown(() => Process.runSync('chmod', ['644', path]));
      return _run(project);
    }

    test(
      'has its implements Symbol read by the disk spelling',
      skip: unreadablePathSkipReason(),
      () async {
        final report = await runUnreadable(
          await _project(
            _record(code: ['$_fr:$written:Cafe']),
            extra: {onDisk: 'class Cafe {}\n'},
          ),
        );

        expect(report.warnings, contains('$onDisk: $_unreadable'));
        expect(report.warnings.where((w) => w.contains(written)), isEmpty);
      },
    );
  });
}
