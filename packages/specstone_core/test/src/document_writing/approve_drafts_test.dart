// The test names and file literals are plan text kept as written.
// ignore_for_file: lines_longer_than_80_chars

@Tags(['integration'])
library;

import 'dart:io';

import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/doc_model/doc_splice.dart';
import 'package:specstone_core/src/document_writing/approval.dart';
import 'package:specstone_core/src/document_writing/approval_writes.dart'
    show writeApprovals;
import 'package:specstone_core/src/document_writing/approve_drafts.dart';
import 'package:specstone_core/src/document_writing/audited_copy_store.dart';
import 'package:specstone_core/src/document_writing/models/seen_draft.dart';
import 'package:specstone_core/src/document_writing/set_doc.dart';
import 'package:specstone_core/src/document_writing/write_fault.dart';
import 'package:specstone_core/src/index_query/get_docs.dart' show answerGet;
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/index_store.dart';
import 'package:specstone_core/src/index_query/read_answer.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/rendering/formatter.dart';
import 'package:specstone_core/src/rendering/generated_blocks.dart';
import 'package:specstone_core/src/rendering/line_ending.dart';
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart'
    as check
    show checkOf, edit, loginRecord, loginStory, writeCheckProject;
import '../../helpers/git_repo.dart';
import '../../helpers/no_generators.dart';
import '../../helpers/posix_modes.dart';
import '../../helpers/target_fixture.dart'
    show flutterArchitecture, jasprArchitecture, writeTwinProject;
import '../../helpers/temp_tree.dart';
import '../../helpers/write_fixture.dart';

const _prompt = 'approve? [y/n/q] ';

/// Returns the `approved:` line the doc at [docPath] holds when it carries the
/// hash of its own content: the writer's value, double-quoted.
String approvedMark(Directory root, String docPath) {
  final lfText = toLf(readDoc(root, docPath));
  final hash = writeIn(
    root,
    (s) => approvalHashOf(lfText, s.docTypeAt(docPath)),
  );
  return 'approved: "$hash"';
}

/// Whether a walk of [root] shows the doc at [docPath].
bool walksDoc(Directory root, String docPath) => writeIn(
  root,
  (s) => approveDryRun(
    s,
    generators: noGenerators,
  ).text.contains('`docs/$docPath`'),
);

/// Returns an LF feature body whose ApprovalHash matches `shape`, found by
/// trying a counter in the text.
String bodyWithHash(Directory root, String docPath, RegExp shape) =>
    writeIn(root, (s) {
      for (var i = 0; i < 100000; i++) {
        final body = '# Signup\n\n## Problem\n\nUsers create an account $i.\n';
        final hash = approvalHashOf(body, s.docTypeAt(docPath));
        if (shape.hasMatch(hash)) {
          return body;
        }
      }
      throw StateError('no text hashes to $shape');
    });

/// Returns the given answers in order, then null.
String? Function() answers(List<String?> list) {
  final queue = [...list];
  return () => queue.isEmpty ? null : queue.removeAt(0);
}

void main() {
  final skipGit = hasGit ? null : 'git is not available';

  test('y removes draft and writes approved, text unchanged', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['signup'],
        readLine: answers(['y', 'y']),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(
      out.toString(),
      startsWith('### Draft 1/2 · Signup\n`docs/$signupFeature`\n'),
    );
    expect(out.toString(), contains('+# Signup\n'));
    expect(out.toString(), contains(_prompt));
    expect(
      readDoc(root, signupFeature),
      '---\n${approvedMark(root, signupFeature)}\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
    );
    expect(
      readDoc(root, signupArch),
      startsWith('---\n${approvedMark(root, signupArch)}\n---\n'),
    );
  });

  test(
    'the prompt holds no lock, and a draft edited meanwhile shows again',
    () async {
      final root = await writeWriteProject();
      final out = StringBuffer();
      var calls = 0;
      String? answer() {
        if (calls++ == 0) {
          // another write lands while the Owner reads: it needs the write lock, so none is held
          final base =
              getDoc(root, 'feature:signup#problem')['base']! as String;
          writeIn(
            root,
            (s) => answerSet(
              s,
              SetRequest.parse('feature:signup#problem@$base'),
              'Users sign up.\n',
              generators: noGenerators,
            ),
          );
        }
        return calls <= 2 ? 'y' : 'q';
      }

      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answer,
          out: out,
          generators: noGenerators,
        ),
      );
      expect(
        '### Draft 1/2 · Signup\n'.allMatches(out.toString()),
        hasLength(2),
      );
      expect(
        readDoc(root, signupFeature),
        contains(approvedMark(root, signupFeature)),
      );
      expect(readDoc(root, signupFeature), contains('Users sign up.\n'));
    },
  );

  test('a draft at position 2 edited while the prompt waits shows again as Draft 2/2', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    var calls = 0;
    String? answer() {
      calls++;
      if (calls == 1) return 'n';
      if (calls == 2) {
        docFile(
          root,
          signupArch,
        ).writeAsStringSync('${readDoc(root, signupArch)}\nMore.\n');
        return 'y';
      }
      return 'q';
    }

    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['feature:signup'],
        readLine: answer,
        out: out,
        generators: noGenerators,
      ),
    );
    expect('### Draft 1/2 · Signup\n'.allMatches(out.toString()), hasLength(1));
    expect(
      '### Draft 2/2 · Signup architecture\n'.allMatches(out.toString()),
      hasLength(2),
    );
    expect(out.toString(), isNot(contains('/3')));
    expect(readDoc(root, signupArch), startsWith('---\ndraft: true\n'));
  });

  test(
    'an edited doc shows only the hunks changed since its approved commit',
    () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature': '---\napproved: true\n---\n\n# Signup\n\n## Problem\nUsers create an account.\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'user.name', 't']).exitCode, 0);
      expect(git(root, ['config', 'user.email', 't@t']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      File('${root.path}/docs/$signupFeature').writeAsStringSync(
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\nUsers sign up.\n',
      );
      commitAll(root, 'edited as a draft');
      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['q']),
          out: out,
          generators: noGenerators,
        ),
      );
      expect(out.toString(), contains('@@ -'));
      expect(out.toString(), contains('-Users create an account.\n'));
      expect(out.toString(), contains('+Users sign up.\n'));
      expect(out.toString(), isNot(contains('# Signup')));
    },
    skip: skipGit,
  );

  test('a project below the repository top-level shows an edited draft with no rename line', () async {
    final repo = await writeTree({
      for (final MapEntry(:key, :value) in writeProject.entries)
        'sub/$key': value,
      'sub/docs/$signupFeature': '---\napproved: true\n---\n\n# Signup\n\n## Problem\nUsers create an account.\n',
    });
    final root = Directory('${repo.path}/sub');
    expect(git(repo, ['init', '-q']).exitCode, 0);
    expect(git(repo, ['config', 'core.autocrlf', 'false']).exitCode, 0);
    commitAll(repo, 'approved');
    File('${root.path}/docs/$signupFeature').writeAsStringSync(
      '---\ndraft: true\n---\n\n# Signup\n\n## Problem\nUsers sign up.\n',
    );
    commitAll(repo, 'edited as a draft');

    final view = writeIn(
      root,
      (s) =>
          approveDryRun(s, names: ['feature:signup'], generators: noGenerators),
    ).text;

    expect(
      view,
      startsWith('### Draft 1/2 · Signup\n`docs/$signupFeature`\n\n'),
    );
    expect(view, isNot(contains('renamed from')));
    expect(view, contains('| old     | approved copy in commit `'));
  }, skip: skipGit);

  test(
    'a draft with no approved version in git shows the whole file',
    () async {
      final root = await writeWriteProject();
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'user.name', 't']).exitCode, 0);
      expect(git(root, ['config', 'user.email', 't@t']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'only ever a draft');
      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['q']),
          out: out,
          generators: noGenerators,
        ),
      );
      expect(
        out.toString(),
        startsWith(
          '### Draft 1/2 · Signup\n'
          '`docs/$signupFeature`\n',
        ),
      );
      expect(
        out.toString(),
        contains('| old     | none: no commit holds an approved copy |\n'),
      );
      expect(
        out.toString(),
        contains(
          '+## Problem\n+\n+Users create an account.\n```\n\n'
          'New sentences:\n- Users create an account.\n$_prompt',
        ),
      );
    },
    skip: skipGit,
  );

  test(
    'several names walk the union of their drafts in tree order, each once',
    () async {
      final root = await writeWriteProject();
      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup', 'user_story:login/reset_password', 'login'],
          readLine: answers(List.filled(12, 'n')),
          out: out,
          generators: noGenerators,
        ),
      );
      final shown = out.toString();
      final positions = [
        for (final path in [
          story1,
          fr12,
          story3,
          fr31,
          fr32,
          signupFeature,
          signupArch,
        ])
          shown.indexOf('`docs/$path`\n'),
      ];
      expect(positions, everyElement(isNonNegative));
      expect([...positions]..sort(), positions);
      expect(_prompt.allMatches(shown), hasLength(7));
    },
  );

  test(
    'a name no doc carries among several is doc_not_found, and nothing shows',
    () async {
      final root = await writeWriteProject();
      final out = StringBuffer();
      expect(
        () => writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['feature:signup', 'feature:nosuch'],
            readLine: answers(['y']),
            out: out,
            generators: noGenerators,
          ),
        ),
        throwsA(
          isA<IndexFault>().having(
            (f) => f.code,
            'code',
            IndexFaultCode.docNotFound,
          ),
        ),
      );
      expect(out.toString(), isEmpty);
      expect(readDoc(root, signupFeature), startsWith('---\ndraft: true\n'));
    },
  );

  test('the walk prints the view before its prompt', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['architecture:signup'],
        readLine: answers(['q']),
        out: out,
        generators: noGenerators,
      ),
    );
    final shown = out.toString();
    expect(shown.indexOf('### Draft 1/1 · '), isNonNegative);
    expect(shown.indexOf('### Draft 1/1 · '), lessThan(shown.indexOf(_prompt)));
    expect(shown, isNot(contains('==> ')));
  });

  group('approveDryRun', () {
    test(
      'dry run prints each draft in tree order and writes nothing',
      () async {
        final root = await writeWriteProject();
        final answer = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['feature:signup'],
            generators: noGenerators,
          ),
        );
        final shown = answer.text;
        expect(shown.indexOf('### Draft 1/2 · '), isNonNegative);
        expect(
          shown.indexOf('### Draft 1/2 · '),
          lessThan(shown.indexOf('### Draft 2/2 · ')),
        );
        expect(shown, contains('`docs/$signupFeature`'));
        expect(
          shown.indexOf('`docs/$signupFeature`'),
          lessThan(shown.indexOf('`docs/$signupArch`')),
        );
        expect(shown, contains('`\n\n| field   | value |'));
        expect(shown, contains('\n\n### Draft 2/2 · '));
        expect(shown, endsWith('\n'));
        expect(answer.json, containsPair('count', 2));
        expect(readDoc(root, signupFeature), startsWith('---\ndraft: true\n'));
        expect(readDoc(root, signupArch), startsWith('---\ndraft: true\n'));
      },
    );

    test('a draft whose file is gone is not counted in Draft n/m', () async {
      final root = await writeWriteProject();
      final answer = writeIn(root, (s) {
        // the index already holds both drafts; the file goes before selection
        docFile(root, signupFeature).deleteSync();
        return approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        );
      });
      expect(answer.text, startsWith('### Draft 1/1 · Signup architecture\n'));
      expect(answer.text, isNot(contains('/2')));
      expect('### Draft '.allMatches(answer.text), hasLength(1));
    });

    test('the walk prints what the dry run prints, view for view', () async {
      final root = await writeWriteProject();
      for (final (:context, :color) in [
        (context: null, color: false),
        (context: 0, color: true),
      ]) {
        final out = StringBuffer();
        writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['login'],
            readLine: answers(List.filled(9, 'n')),
            out: out,
            context: context,
            color: color,
            generators: noGenerators,
          ),
        );
        final dry = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['login'],
            context: context,
            color: color,
            generators: noGenerators,
          ),
        );
        expect(_prompt.allMatches(out.toString()), hasLength(5));
        expect(
          out.toString().replaceAll(_prompt, ''),
          dry.text.replaceAll('\n\n### Draft ', '\n### Draft '),
        );
      }
    });

    test('dry run with no draft says so', () async {
      final root = await writeWriteProject();
      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['architecture:login'],
          generators: noGenerators,
        ),
      );
      expect(answer.text, 'no draft waits for approval\n');
      expect(answer.json, {
        'drafts': <Object>[],
        'count': 0,
        'approveMode': 'ask',
        'rewritten': <Object>[],
        'deleted': <Object>[],
      });
    });

    group('the approve mode', () {
      for (final variable in [null, '', 'ask']) {
        test(
          'the JSON names the ask mode when the variable is ${variable == null ? 'unset' : "'$variable'"}',
          () async {
            final root = await writeWriteProject();
            final answer = writeIn(
              root,
              (s) => approveDryRun(
                s,
                names: ['feature:signup'],
                approveModeVariable: variable,
                generators: noGenerators,
              ),
            );
            expect(answer.json['approveMode'], 'ask');
            expect(answer.warnings, isEmpty);
          },
        );
      }

      test('the JSON names the auto mode for auto alone', () async {
        final root = await writeWriteProject();
        final answer = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['feature:signup'],
            approveModeVariable: 'auto',
            generators: noGenerators,
          ),
        );
        expect(answer.json['approveMode'], 'auto');
        expect(answer.warnings, isEmpty);
      });

      for (final value in ['AUTO', ' auto', 'yes']) {
        test(
          "any other value falls back to ask with one warning naming it: '$value'",
          () async {
            final root = await writeWriteProject();
            final answer = writeIn(
              root,
              (s) => approveDryRun(
                s,
                names: ['feature:signup'],
                approveModeVariable: value,
                generators: noGenerators,
              ),
            );
            expect(answer.json['approveMode'], 'ask');
            expect(answer.warnings, [
              'SPECSTONE_APPROVE_MODE=$value is neither ask nor auto; ask is used',
            ]);
          },
        );
      }

      test('the empty scope still names the mode', () async {
        final root = await writeWriteProject();
        final answer = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['architecture:login'],
            approveModeVariable: 'auto',
            generators: noGenerators,
          ),
        );
        expect(answer.json, {
          'drafts': <Object>[],
          'count': 0,
          'approveMode': 'auto',
          'rewritten': <Object>[],
          'deleted': <Object>[],
        });
      });
    });

    test('a name no doc carries fails before printing', () async {
      final root = await writeWriteProject();
      expect(
        () => writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['feature:signup', 'feature:nosuch'],
            generators: noGenerators,
          ),
        ),
        throwsA(
          isA<IndexFault>().having(
            (f) => f.code,
            'code',
            IndexFaultCode.docNotFound,
          ),
        ),
      );
    });

    test('colour marks the diff lines', () async {
      final root = await writeWriteProject();
      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          color: true,
          generators: noGenerators,
        ),
      );
      expect(answer.text, contains('\x1b[32m+# Signup'));
    });

    test('context sets the lines kept around a change', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature': '---\napproved: true\n---\n\n# Signup\n\n## Problem\nUsers create an account.\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'user.name', 't']).exitCode, 0);
      expect(git(root, ['config', 'user.email', 't@t']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      File('${root.path}/docs/$signupFeature').writeAsStringSync(
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\nUsers sign up.\n',
      );
      commitAll(root, 'edited as a draft');
      String viewWith(int? context) => writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          context: context,
          generators: noGenerators,
        ),
      ).text;
      final whole = viewWith(null);
      final narrow = viewWith(0);
      expect(narrow, contains('-Users create an account.\n+Users sign up.\n'));
      expect(whole, contains('-Users create an account.\n+Users sign up.\n'));
      expect(narrow, isNot(equals(whole)));
    }, skip: skipGit);
  });

  group('audited copies', () {
    Future<Directory> project() => writeWriteProject();

    /// The audited copy of the doc at [docPath] saved at its current text.
    String? auditedCopyOf(Directory root, String docPath) =>
        AuditedCopyStore(root)
            .find(docPath, baseHashOf(toLf(readDoc(root, docPath))));

    test('a json dry run saves an audited copy of each listed draft', () async {
      final root = await project();
      final before = treeBytes(root);

      final answer = writeIn(
        root,
        (s) =>
            approveDryRun(s, saveAuditedCopies: true, generators: noGenerators),
      );

      expect(answer.json, containsPair('count', isPositive));
      for (final docPath in [signupFeature, signupArch, story1]) {
        expect(auditedCopyOf(root, docPath), toLf(readDoc(root, docPath)));
      }
      expect(auditedCopyOf(root, loginFeature), isNull);
      final after = treeBytes(root);
      for (final MapEntry(:key, :value) in before.entries) {
        if (key.startsWith('docs/')) expect(after[key], value, reason: key);
      }
    });

    test('a text dry run saves no audited copy', () async {
      final root = await project();

      writeIn(root, (s) => approveDryRun(s, generators: noGenerators));

      expect(
        Directory('${root.path}/.specstone/audited').existsSync(),
        isFalse,
      );
    });

    test('the review views save no audited copy', () async {
      final root = await project();
      final session = ReadSession.open(
        templates: TemplateResolver(),
        workingDirectory: root,
        homeDirectory: testHome(),
      );
      try {
        expect(draftViewsOf(session), isNotEmpty);
      } finally {
        session.close();
      }

      expect(
        Directory('${root.path}/.specstone/audited').existsSync(),
        isFalse,
      );
    });

    test("an approval prunes the audited copies of the draft it approves and keeps another draft's", () async {
      final root = await project();
      writeIn(
        root,
        (s) =>
            approveDryRun(s, saveAuditedCopies: true, generators: noGenerators),
      );
      final seen = SeenDraft(
        name: 'feature:signup',
        hash: getDoc(root, 'feature:signup')['base']! as String,
      );

      writeIn(root, (s) => approveNamed(s, [seen], generators: noGenerators));

      expect(
        Directory('${root.path}/.specstone/audited/$signupFeature')
            .existsSync(),
        isFalse,
      );
      expect(auditedCopyOf(root, signupArch), isNotNull);
    });
  });

  group('the changed sections of a json dry run under --audit', () {
    const address = 'user_story:login/email_login';

    /// The project with an audited copy of the story saved at its hash.
    Future<(Directory, String)> auditedProject() async {
      final root = await writeWriteProject();
      final hash = getDoc(root, address)['base']! as String;
      writeIn(
        root,
        (s) =>
            approveDryRun(s, saveAuditedCopies: true, generators: noGenerators),
      );
      return (root, hash);
    }

    void editStory(Directory root, Map<String, String> replacements) {
      var text = readDoc(root, story1);
      for (final MapEntry(:key, :value) in replacements.entries) {
        text = text.replaceFirst(key, value);
      }
      docFile(root, story1).writeAsStringSync(text);
    }

    Future<String> auditFile(String text) async {
      final folder = await writeTree({'audit.md': text});
      return '${folder.path}/audit.md';
    }

    ReadAnswer dryRun(Directory root, List<String> audits) => writeIn(
      root,
      (s) => approveDryRun(
        s,
        saveAuditedCopies: true,
        auditPaths: audits,
        workingDirectory: root,
        generators: noGenerators,
      ),
    );

    List<Map<String, Object?>> entriesOf(ReadAnswer answer) =>
        (answer.json['drafts']! as List).cast<Map<String, Object?>>();

    Map<String, Object?> entryOf(ReadAnswer answer, String doc) =>
        entriesOf(answer).singleWhere((entry) => entry['doc'] == doc);

    const editedUseCase = {'Sign in with an email.': 'Sign in with a phone.'};
    const editedTwo = {
      ...editedUseCase,
      '- **Given** a registered email': '- **Given** a registered phone',
    };

    test(
      'dry run lists the sections changed since the audit in doc order',
      () async {
        final (root, hash) = await auditedProject();
        editStory(root, editedTwo);
        final audit = await auditFile(
          'Audited: $address@$hash\nFindings: none',
        );

        final answer = dryRun(root, [audit]);

        expect(entryOf(answer, address)['changedSections'], [
          'use_case',
          'acceptance_criteria',
        ]);
        expect(answer.warnings, isEmpty);
      },
    );

    test(
      'dry run lists every section of a draft no audit part names',
      () async {
        final (root, _) = await auditedProject();
        final other = getDoc(root, 'feature:signup')['base']! as String;
        final audit = await auditFile(
          'Audited: feature:signup@$other\nFindings: none',
        );

        final answer = dryRun(root, [audit]);

        expect(entryOf(answer, address)['changedSections'], [
          'use_case',
          'acceptance_criteria',
        ]);
      },
    );

    test('dry run gives an empty list for a draft its audit names and no section changed', () async {
      final (root, _) = await auditedProject();
      final hash = getDoc(root, 'feature:signup')['base']! as String;
      final audit = await auditFile(
        'Audited: feature:signup@$hash\nFindings: none',
      );

      final answer = dryRun(root, [audit]);

      expect(entryOf(answer, 'feature:signup')['changedSections'], isEmpty);
    });

    test('dry run compares before it saves, so a draft audited at its current hash with no saved copy has no changed sections', () async {
      final root = await writeWriteProject();
      final hash = getDoc(root, address)['base']! as String;
      final audit = await auditFile('Audited: $address@$hash\nFindings: none');

      final answer = dryRun(root, [audit]);

      expect(entryOf(answer, address), isNot(contains('changedSections')));
    });

    test('dry run gives no changed sections for a draft with no audited copy or a change outside its sections', () async {
      final (root, hash) = await auditedProject();
      editStory(root, {'# Sign in with email': '# Sign in by email'});
      final audit = await auditFile(
        [
          'Audited: $address@$hash',
          'Audited: feature:signup@abcdef012345',
          'Findings: none',
        ].join('\n'),
      );

      final answer = dryRun(root, [audit]);

      expect(entryOf(answer, address), isNot(contains('changedSections')));
      expect(
        entryOf(answer, 'feature:signup'),
        isNot(contains('changedSections')),
      );
      expect(answer.warnings, isEmpty);
    });

    test("dry run lists a changed section though it saves the draft's current text", () async {
      final (root, hash) = await auditedProject();
      editStory(root, editedUseCase);
      final audit = await auditFile('Audited: $address@$hash\nFindings: none');

      final answer = dryRun(root, [audit]);

      expect(entryOf(answer, address)['changedSections'], ['use_case']);
      expect(
        AuditedCopyStore(root)
            .find(story1, baseHashOf(toLf(readDoc(root, story1)))),
        toLf(readDoc(root, story1)),
      );
    });

    test('dry run changed sections read a CRLF audit report with a byte order mark', () async {
      final (root, hash) = await auditedProject();
      editStory(root, editedUseCase);
      final audit = await auditFile(
        '\uFEFFAudited: $address@$hash\r\nFindings: none\r\n',
      );

      final answer = dryRun(root, [audit]);

      expect(entryOf(answer, address)['changedSections'], ['use_case']);
    });

    test('dry run with an unreadable audit report warns and adds no changed sections', () async {
      final root = await writeWriteProject();
      final missing = '${root.path}/no_such_audit.md';

      final answer = dryRun(root, [missing]);

      for (final entry in entriesOf(answer)) {
        expect(entry, isNot(contains('changedSections')));
      }
      expect(answer.warnings, hasLength(1));
      expect(
        answer.warnings.single,
        startsWith('report $missing unreadable: '),
      );
    });

    test('dry run without an audit report adds no changed sections', () async {
      final (root, _) = await auditedProject();
      editStory(root, editedUseCase);

      final answer = dryRun(root, const []);

      for (final entry in entriesOf(answer)) {
        expect(entry, isNot(contains('changedSections')));
      }
    });
  });

  group('approveNamed', () {
    /// The draft at [address] with the hash `get --json` prints as base.
    SeenDraft seen(Directory root, String address) => SeenDraft(
      name: address,
      hash: getDoc(root, address)['base']! as String,
    );

    test('approves each named draft with its hash and no prompt, one line per draft in tree order', () async {
      final root = await writeWriteProject();
      final answer = writeIn(
        root,
        (s) => approveNamed(s, [
          seen(root, 'feature:signup'),
          seen(root, 'fr:login/email_login/lock_after_failures'),
          seen(root, 'user_story:login/email_login'),
        ], generators: noGenerators),
      );
      expect(
        answer.text,
        'approved user_story:login/email_login\n'
        'approved fr:login/email_login/lock_after_failures\n'
        'approved feature:signup\n',
      );
      expect(answer.json, {
        'approved': [
          'user_story:login/email_login',
          'fr:login/email_login/lock_after_failures',
          'feature:signup',
        ],
        'rewritten': <Object>[],
        'deleted': <Object>[],
      });
      expect(
        readDoc(root, signupFeature),
        '---\n${approvedMark(root, signupFeature)}\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
      );
      expect(
        readDoc(root, story1),
        contains('\n${approvedMark(root, story1)}\n'),
      );
      expect(readDoc(root, story1), isNot(contains('draft: true')));
      expect(readDoc(root, fr12), isNot(contains('draft: true')));
    });

    test('writing no approval writes no file and needs no home folder, as an all-asked approve --auto does', () async {
      final root = await writeWriteProject();
      // A session's index files are no write of the call.
      writeInNoHome(root, (_) {});
      Set<String> paths() => {
        for (final path in treeBytes(root).keys)
          if (!path.startsWith('.specstone/index.')) path,
      };
      final before = paths();

      final refresh = writeInNoHome(
        root,
        (s) => writeApprovals(s, const [], generators: noGenerators),
      );

      expect(refresh.steps, isEmpty);
      expect(paths(), before);
    });

    test('a read-only draft among the named ones refuses them all and approves none', () async {
      // Anti-goal: a refusal leaves no file behind, with or without a block
      // refresh in the write.
      final root = await writeWriteProject();
      final drafts = [
        seen(root, 'feature:signup'),
        seen(root, 'fr:login/email_login/lock_after_failures'),
        seen(root, 'user_story:login/email_login'),
      ];
      final signup = docFile(root, signupFeature);
      Process.runSync('chmod', ['444', signup.path]);
      addTearDown(() => Process.runSync('chmod', ['644', signup.path]));
      final before = {
        for (final docPath in [story1, fr11, signupFeature])
          docPath: readDoc(root, docPath),
      };

      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, drafts, generators: noGenerators),
        ),
        throwsA(
          isA<RenderFault>().having(
            (fault) => fault.code,
            'code',
            RenderFaultCode.outputNotWritable,
          ),
        ),
      );
      expect({
        for (final docPath in before.keys) docPath: readDoc(root, docPath),
      }, before);
    }, skip: unreadablePathSkipReason() ?? false);

    test(
      'a name approves only the draft it names, never the drafts under it',
      () async {
        final root = await writeWriteProject();
        writeIn(
          root,
          (s) => approveNamed(s, [
            seen(root, 'feature:signup'),
          ], generators: noGenerators),
        );
        expect(
          readDoc(root, signupFeature),
          contains(approvedMark(root, signupFeature)),
        );
        expect(readDoc(root, signupArch), startsWith('---\ndraft: true\n'));
      },
    );

    test("writes the bytes the Owner's y writes, CRLF and BOM kept, and the get hash matches", () async {
      final walked = await writeWriteProject();
      final named = await writeWriteProject();
      for (final root in [walked, named]) {
        final file = docFile(root, signupFeature);
        final crlf = file.readAsStringSync().replaceAll('\n', '\r\n');
        file.writeAsBytesSync([0xEF, 0xBB, 0xBF, ...crlf.codeUnits]);
      }
      writeIn(
        walked,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['y', 'n']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      writeIn(
        named,
        (s) => approveNamed(s, [
          seen(named, 'feature:signup'),
        ], generators: noGenerators),
      );
      expect(
        docFile(named, signupFeature).readAsBytesSync(),
        docFile(walked, signupFeature).readAsBytesSync(),
      );
      expect(docFile(named, signupFeature).readAsBytesSync().take(3), [
        0xEF,
        0xBB,
        0xBF,
      ]);
    });

    test('a draft changed since its hash was taken is base_mismatch, exit 75, naming each changed draft, and nothing is approved', () async {
      final root = await writeWriteProject();
      final drafts = [
        seen(root, 'feature:signup'),
        seen(root, 'architecture:signup'),
        seen(root, 'user_story:login/email_login'),
      ];
      final base = getDoc(root, 'feature:signup#problem')['base']! as String;
      writeIn(
        root,
        (s) => answerSet(
          s,
          SetRequest.parse('feature:signup#problem@$base'),
          'Users sign up.\n',
          generators: noGenerators,
        ),
      );
      docFile(
        root,
        story1,
      ).writeAsStringSync('${readDoc(root, story1)}\nMore.\n');
      final signupBefore = readDoc(root, signupFeature);
      final archBefore = readDoc(root, signupArch);
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, drafts, generators: noGenerators),
        ),
        throwsA(
          isA<WriteFault>()
              .having((f) => f.code, 'code', WriteFaultCode.baseMismatch)
              .having((f) => f.exitStatus, 'exitStatus', 75)
              .having((f) => f.file, 'file', story1)
              .having((f) => f.key, 'key', 'doc')
              .having((f) => f.relatedFiles, 'relatedFiles', [signupFeature])
              .having(
                (f) => f.message,
                'message',
                'changed since their hash was taken: '
                    'user_story:login/email_login, feature:signup; approve '
                    'each with its new hash',
              )
              .having((f) => f.run, 'run', [
                'specstone get user_story:login/email_login --json',
                'specstone get feature:signup --json',
              ]),
        ),
      );
      expect(readDoc(root, signupFeature), signupBefore);
      expect(readDoc(root, signupArch), archBefore);
    });

    test('a named doc that is no draft is draft_not_found, exit 65, naming it, and nothing is approved', () async {
      final root = await writeWriteProject();
      final before = readDoc(root, signupFeature);
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, [
            seen(root, 'feature:signup'),
            seen(root, 'feature:login'),
          ], generators: noGenerators),
        ),
        throwsA(
          isA<WriteFault>()
              .having((f) => f.code, 'code', WriteFaultCode.draftNotFound)
              .having((f) => f.exitStatus, 'exitStatus', 65)
              .having(
                (f) => f.message,
                'message',
                'feature:login is no draft waiting for approval',
              ),
        ),
      );
      expect(readDoc(root, signupFeature), before);
    });

    test(
      'a name no doc carries is doc_not_found, and nothing is approved',
      () async {
        final root = await writeWriteProject();
        final before = readDoc(root, signupFeature);
        expect(
          () => writeIn(
            root,
            (s) => approveNamed(s, [
              seen(root, 'feature:signup'),
              const SeenDraft(name: 'feature:nosuch', hash: '000000000000'),
            ], generators: noGenerators),
          ),
          throwsA(
            isA<IndexFault>().having(
              (f) => f.code,
              'code',
              IndexFaultCode.docNotFound,
            ),
          ),
        );
        expect(readDoc(root, signupFeature), before);
      },
    );

    test('a bare name 2 docs carry is argument_invalid', () async {
      final root = await writeWriteProject();
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, [
            const SeenDraft(name: 'signup', hash: '000000000000'),
          ], generators: noGenerators),
        ),
        throwsA(
          isA<IndexFault>().having(
            (f) => f.code,
            'code',
            IndexFaultCode.argumentInvalid,
          ),
        ),
      );
    });

    test('a bare name one typed draft carries approves it', () async {
      final root = await writeWriteProject();
      final hash = seen(root, 'user_story:login/email_login').hash;
      writeIn(
        root,
        (s) => approveNamed(s, [
          SeenDraft(name: 'login/email_login', hash: hash),
        ], generators: noGenerators),
      );
      expect(readDoc(root, story1), contains(approvedMark(root, story1)));
    });
  });

  test('n keeps a draft, q ends the walk', () async {
    final root = await writeWriteProject();
    final before = readDoc(root, story1);
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['login'],
        readLine: answers(['n', 'q']),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(_prompt.allMatches(out.toString()), hasLength(2));
    expect(readDoc(root, story1), before);
    expect(readDoc(root, fr12), contains('draft: true'));
    expect(readDoc(root, story3), contains('draft: true'));
  });

  test('another answer repeats the prompt', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['architecture:signup'],
        readLine: answers(['x', 'y']),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(_prompt.allMatches(out.toString()), hasLength(2));
    expect(
      readDoc(root, signupArch),
      startsWith('---\n${approvedMark(root, signupArch)}\n---\n'),
    );
    expect(
      '### Draft 1/1 · Signup architecture\n'.allMatches(out.toString()),
      hasLength(1),
    );
  });

  test('no draft in scope prints one line', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['architecture:login'],
        readLine: answers([]),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(out.toString(), 'no draft waits for approval\n');
  });

  test('an untyped draft is not walked', () async {
    final root = await writeWriteProject(
      extra: {'docs/notes.md': '---\ndraft: true\n---\n# N\n'},
    );
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        readLine: answers(List.filled(12, 'n')),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(_prompt.allMatches(out.toString()), hasLength(9));
    expect(out.toString(), isNot(contains('notes.md')));
  });

  test('a draft carrying approved: true gets the hash in its place, one approved line', () async {
    final root = await writeWriteProject(
      extra: {
        'docs/$signupFeature':
            '---\ndraft: true\napproved: true\n---\n\n# Signup\n',
      },
    );
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['feature:signup'],
        readLine: answers(['y', 'q']),
        out: StringBuffer(),
        generators: noGenerators,
      ),
    );
    expect(
      readDoc(root, signupFeature),
      '---\n${approvedMark(root, signupFeature)}\n---\n\n# Signup\n',
    );
  });

  test('a draft deleted while the prompt waits is skipped', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    var calls = 0;
    String? answer() {
      if (calls++ == 0) docFile(root, signupFeature).deleteSync();
      return calls == 1 ? 'y' : 'q';
    }

    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['signup'],
        readLine: answer,
        out: out,
        generators: noGenerators,
      ),
    );
    expect(hasDoc(root, signupFeature), isFalse);
    expect(readDoc(root, signupArch), contains('draft: true'));
    expect(out.toString(), contains('`docs/$signupArch`\n'));
  });

  test('a peer commit while the prompt waits approves the draft in one run, with no second prompt', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    var runs = 0;
    var answered = 0;
    writeIn(root, (s) {
      runs++;
      String? answer() {
        if (answered++ > 0) return 'q';
        final peer = IndexStore.open(s.project.projectRoot);
        try {
          peer.write(() => peer.deleteDoc(persona));
        } finally {
          peer.close();
        }
        return 'y';
      }

      approveDrafts(
        s,
        names: ['signup'],
        readLine: answer,
        out: out,
        generators: noGenerators,
      );
    });
    expect(runs, 1);
    expect(_prompt.allMatches(out.toString()), hasLength(2));
    expect(readDoc(root, signupFeature), startsWith('---\napproved: "'));
  });

  test('a lock held past the busy timeout is index_busy, and approvals already written stay', () async {
    final root = await writeWriteProject();
    writeIn(root, (_) {}); // creates the index
    final other = sqlite3.open('${root.path}/.specstone/index.sqlite');
    addTearDown(other.close);
    var calls = 0;
    String? answer() {
      if (calls++ == 1) other.execute('BEGIN IMMEDIATE');
      return 'y';
    }

    expect(
      () => writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['signup'],
          readLine: answer,
          out: StringBuffer(),
          generators: noGenerators,
        ),
        busyTimeout: const Duration(milliseconds: 200),
      ),
      throwsA(isA<IndexFault>().having((f) => f.exitStatus, 'exitStatus', 75)),
    );
    expect(readDoc(root, signupFeature), startsWith('---\napproved: "'));
    expect(readDoc(root, signupArch), contains('draft: true'));
  });

  test('the end of input ends the walk', () async {
    final root = await writeWriteProject();
    final out = StringBuffer();
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        readLine: answers([]),
        out: out,
        generators: noGenerators,
      ),
    );
    expect(_prompt.allMatches(out.toString()), hasLength(1));
    expect(readDoc(root, signupFeature), contains('draft: true'));
    expect(readDoc(root, story1), contains('draft: true'));
  });

  test('approval keeps the line endings of the file', () async {
    final root = await writeWriteProject();
    File('${root.path}/docs/$signupFeature')
        .writeAsStringSync('---\r\ndraft: true\r\n---\r\n\r\n# Signup\r\n');
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['feature:signup'],
        readLine: answers(['y', 'q']),
        out: StringBuffer(),
        generators: noGenerators,
      ),
    );
    expect(
      readDoc(root, signupFeature),
      '---\r\n${approvedMark(root, signupFeature)}\r\n---\r\n\r\n# Signup\r\n',
    );
  });

  test(
    'approve refuses a doc that is not UTF-8 and leaves its bytes unchanged',
    () async {
      final root = await writeWriteProject();
      final bytes = [
        ...docFile(root, signupFeature).readAsBytesSync(),
        0xFF,
        0x0A,
      ];
      docFile(root, signupFeature).writeAsBytesSync(bytes);
      expect(
        () => writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['feature:signup'],
            readLine: answers(['y']),
            out: StringBuffer(),
            generators: noGenerators,
          ),
        ),
        throwsA(
          isA<RenderFault>().having(
            (f) => f.message,
            'message',
            'cannot write $signupFeature: not UTF-8 text',
          ),
        ),
      );
      expect(docFile(root, signupFeature).readAsBytesSync(), bytes);
    },
  );

  test('approve keeps the BOM of a doc and sees its frontmatter', () async {
    final root = await writeWriteProject();
    final file = docFile(root, signupFeature);
    file.writeAsBytesSync([0xEF, 0xBB, 0xBF, ...file.readAsBytesSync()]);
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['feature:signup'],
        readLine: answers(['y', 'q']),
        out: StringBuffer(),
        generators: noGenerators,
      ),
    );
    final after = file.readAsBytesSync();
    expect(after.take(3), [0xEF, 0xBB, 0xBF]);
    expect(
      String.fromCharCodes(after.skip(3)),
      startsWith('---\n${approvedMark(root, signupFeature)}\n---\n'),
    );
  });

  test('y on a draft with padded table cells writes the hash and lays the doc out', () async {
    const padded =
        '---\ndraft: true\n---\n\n# Signup architecture\n\n## Components\n'
        '| Component   | Responsibility |\n|-------------|----------------|\n'
        '| Signup form | Collects the email |\n';
    final root = await writeWriteProject(extra: {'docs/$signupArch': padded});
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['architecture:signup'],
        readLine: answers(['y']),
        out: StringBuffer(),
        generators: noGenerators,
      ),
    );
    expect(
      readDoc(root, signupArch),
      '---\n${approvedMark(root, signupArch)}\n---\n\n# Signup architecture\n\n## Components\n\n'
      '| Component | Responsibility |\n|---|---|\n'
      '| Signup form | Collects the email |\n',
    );
  });

  test('y on a draft the formatter refuses puts the hash at its field-order slot and keeps every other byte', () async {
    const refused =
        '---\ncovers:\n  - app/lib/src/signup/\ndraft: true\n---\n\n# Signup architecture\n\n## Bogus\nB.\n\n## Components\n'
        '| Component   | Responsibility |\n|-------------|----------------|\n'
        '| Signup form | Collects the email |\n';
    final root = await writeWriteProject(extra: {'docs/$signupArch': refused});
    writeIn(
      root,
      (s) => approveDrafts(
        s,
        names: ['architecture:signup'],
        readLine: answers(['y']),
        out: StringBuffer(),
        generators: noGenerators,
      ),
    );
    expect(
      readDoc(root, signupArch),
      refused.replaceFirst(
        '---\ncovers:\n  - app/lib/src/signup/\ndraft: true\n',
        '---\n${approvedMark(root, signupArch)}\ncovers:\n  - app/lib/src/signup/\n',
      ),
    );
  });

  group('what awaits approval', () {
    const editedFr = 'The system shall check the email and more.\n';

    test('an approved doc edited in an editor is walked, its view showing the edit; one whose hash matches is not', () async {
      final root = await writeWriteProject();
      expect(walksDoc(root, fr11), isFalse);
      docFile(root, fr11).writeAsStringSync(
        readDoc(root, fr11).replaceFirst(
          'The system shall check the email and the password.\n',
          editedFr,
        ),
      );
      expect(walksDoc(root, fr11), isTrue);
      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['fr:login/email_login/validate_credentials'],
          readLine: answers(['q']),
          out: out,
          generators: noGenerators,
        ),
      );
      expect(
        out.toString(),
        contains('+The system shall check the email and more.\n'),
      );
    });

    test('a doc with neither key is walked', () async {
      const unmarked = '# Signup\n\n## Problem\n\nUsers create an account.\n';
      final root = await writeWriteProject(
        extra: {'docs/$signupFeature': unmarked},
      );
      expect(walksDoc(root, signupFeature), isTrue);
    });

    test('walk_drafts: a doc whose frontmatter is not valid YAML is never walked, so a y never writes a hash the index cannot read', () async {
      const broken =
          '---\nstatus: [planned\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n';
      final root = await writeWriteProject(
        extra: {'docs/$signupFeature': broken},
      );
      expect(walksDoc(root, signupFeature), isFalse);
    });

    test('approved: true is walked', () async {
      const mark =
          '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n';
      final root = await writeWriteProject(
        extra: {'docs/$signupFeature': mark},
      );
      expect(walksDoc(root, signupFeature), isTrue);
    });

    test('an approved: value YAML reads as a number is walked even when its digits match, and y writes the hash double-quoted', () async {
      final root = await writeWriteProject();
      final body = bodyWithHash(root, signupFeature, RegExp(r'^[0-9]{12}$'));
      final hash = writeIn(
        root,
        (s) => approvalHashOf(body, s.docTypeAt(signupFeature)),
      );
      docFile(
        root,
        signupFeature,
      ).writeAsStringSync('---\napproved: $hash\n---\n\n$body');
      expect(walksDoc(root, signupFeature), isTrue);
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['y', 'q']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      expect(
        readDoc(root, signupFeature),
        '---\napproved: "$hash"\n---\n\n$body',
      );
      expect(walksDoc(root, signupFeature), isFalse);
    });

    test('y on a draft with an old hash replaces it with the hash of the content now and drops draft', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature': '---\ndraft: true\napproved: "aaaaaaaaaaaa"\n---\n\n# Signup\n\n## Problem\n\nUsers sign up.\n',
        },
      );
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['y', 'q']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      expect(
        readDoc(root, signupFeature),
        '---\n${approvedMark(root, signupFeature)}\n---\n\n# Signup\n\n## Problem\n\nUsers sign up.\n',
      );
      expect(readDoc(root, signupFeature), isNot(contains('aaaaaaaaaaaa')));
    });

    test('n leaves an edited approved doc with its approved: value', () async {
      final root = await writeWriteProject();
      docFile(root, fr11).writeAsStringSync(
        readDoc(root, fr11).replaceFirst(
          'The system shall check the email and the password.\n',
          editedFr,
        ),
      );
      final before = readDoc(root, fr11);
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['fr:login/email_login/validate_credentials'],
          readLine: answers(['n']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      expect(readDoc(root, fr11), before);
    });

    test(
      'y on an edited approved doc writes the new hash and adds no draft key',
      () async {
        final root = await writeWriteProject();
        docFile(root, fr11).writeAsStringSync(
          readDoc(root, fr11).replaceFirst(
            'The system shall check the email and the password.\n',
            editedFr,
          ),
        );
        writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['fr:login/email_login/validate_credentials'],
            readLine: answers(['y', 'q']),
            out: StringBuffer(),
            generators: noGenerators,
          ),
        );
        expect(readDoc(root, fr11), contains(approvedMark(root, fr11)));
        expect(readDoc(root, fr11), isNot(contains('draft:')));
        expect(walksDoc(root, fr11), isFalse);
      },
    );

    test('y on approved: true writes the hash in place of the mark', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature': '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
        },
      );
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['y', 'q']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      expect(
        readDoc(root, signupFeature),
        '---\n${approvedMark(root, signupFeature)}\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
      );
    });

    test('y on a doc with neither key writes the hash at its field-order slot and no draft key', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupArch': '---\ncovers:\n  - app/lib/src/signup/\n---\n\n# Signup architecture\n\n## Components\n\n| Component | Responsibility |\n|---|---|\n| Signup form | Collects the email |\n',
        },
      );
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['architecture:signup'],
          readLine: answers(['y', 'q']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      expect(
        readDoc(root, signupArch),
        startsWith(
          '---\n${approvedMark(root, signupArch)}\ncovers:\n  - app/lib/src/signup/\n---\n',
        ),
      );
      expect(readDoc(root, signupArch), isNot(contains('draft:')));
    });

    test('y on a draft with keys out of order and padded cells leaves a doc format lays out as it is', () async {
      const messy =
          '---\ncovers:\n  - app/lib/src/signup/\ndraft: true\n---\n\n# Signup architecture\n\n## Components\n'
          '| Component   | Responsibility |\n|-------------|----------------|\n'
          '| Signup form | Collects the email |\n';
      final root = await writeWriteProject(extra: {'docs/$signupArch': messy});
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['architecture:signup'],
          readLine: answers(['y']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      final text = readDoc(root, signupArch);
      expect(
        text,
        startsWith('---\n${approvedMark(root, signupArch)}\ncovers:'),
      );
      expect(
        writeIn(root, (s) => layOutDoc(text, s.docTypeAt(signupArch))),
        text,
      );
    });

    test(
      'a layout change alone leaves the approved doc out of the walk',
      () async {
        final root = await writeWriteProject();
        writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['architecture:signup'],
            readLine: answers(['y']),
            out: StringBuffer(),
            generators: noGenerators,
          ),
        );
        expect(walksDoc(root, signupArch), isFalse);
        docFile(root, signupArch).writeAsStringSync(
          readDoc(root, signupArch).replaceFirst(
            '| Component | Responsibility |\n|---|---|\n| Signup form | Collects the email |\n',
            '| Component   | Responsibility      |\n|-------------|---------------------|\n| Signup form | Collects the email |\n',
          ),
        );
        expect(walksDoc(root, signupArch), isFalse);
      },
    );

    group('approveNamed', () {
      SeenDraft seen(Directory root, String address) => SeenDraft(
        name: address,
        hash: getDoc(root, address)['base']! as String,
      );

      test('an edited approved doc awaits approval, and its hash approves it with the new hash written', () async {
        final root = await writeWriteProject();
        docFile(root, fr11).writeAsStringSync(
          readDoc(root, fr11).replaceFirst(
            'The system shall check the email and the password.\n',
            editedFr,
          ),
        );
        final answer = writeIn(
          root,
          (s) => approveNamed(s, [
            seen(root, 'fr:login/email_login/validate_credentials'),
          ], generators: noGenerators),
        );
        expect(
          answer.text,
          'approved fr:login/email_login/validate_credentials\n',
        );
        expect(readDoc(root, fr11), contains(approvedMark(root, fr11)));
        expect(walksDoc(root, fr11), isFalse);
      });

      test(
        'approved: true and neither key await approval and are approved',
        () async {
          final root = await writeWriteProject(
            extra: {
              'docs/$signupFeature': '---\napproved: true\n---\n\n# Signup\n',
              'docs/$signupArch': '# Signup architecture\n',
            },
          );
          final answer = writeIn(
            root,
            (s) => approveNamed(s, [
              seen(root, 'feature:signup'),
              seen(root, 'architecture:signup'),
            ], generators: noGenerators),
          );
          expect(
            answer.text,
            'approved feature:signup\napproved architecture:signup\n',
          );
          expect(
            readDoc(root, signupFeature),
            contains(approvedMark(root, signupFeature)),
          );
          expect(
            readDoc(root, signupArch),
            contains(approvedMark(root, signupArch)),
          );
        },
      );

      test(
        'a number-valued approved: awaits approval even when its digits match',
        () async {
          final root = await writeWriteProject();
          final body = bodyWithHash(
            root,
            signupFeature,
            RegExp(r'^[0-9]{12}$'),
          );
          final hash = writeIn(
            root,
            (s) => approvalHashOf(body, s.docTypeAt(signupFeature)),
          );
          docFile(
            root,
            signupFeature,
          ).writeAsStringSync('---\napproved: $hash\n---\n\n$body');
          writeIn(
            root,
            (s) => approveNamed(s, [
              seen(root, 'feature:signup'),
            ], generators: noGenerators),
          );
          expect(
            readDoc(root, signupFeature),
            '---\napproved: "$hash"\n---\n\n$body',
          );
        },
      );
    });
  });

  group('the lists of a journey draft', () {
    const journeyPath = 'prds/journeys/sign_in/JOURNEY.md';
    final open = generatedOpenMarker('scenario_copy');

    String step(String heading, String link, {String? then}) =>
        '### $heading\n\nstep: $link\n'
        '${then == null ? '' : '$open\n- **Then** $then\n$generatedEndMarker\n'}';

    String journey(String mark, List<String> steps) =>
        '---\n$mark\n---\n\n# Sign in\n\n## Goal\n\nA user signs in.\n\n'
        '## Steps\n\n${steps.join('\n')}';

    test('approve lists no generated marker as new', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$journeyPath': journey('approved: true', [
            step('1. Log in', 'login/email_login#S1'),
          ]),
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, journeyPath).writeAsStringSync(
        journey('draft: true', [
          step('1. Log in', 'login/email_login#S1', then: 'the user is in.'),
        ]),
      );
      commitAll(root, 'edited as a draft');

      final answer = writeIn(
        root,
        (s) => approveDryRun(s, generators: noGenerators),
      );

      final drafts = (answer.json['drafts']! as List)
          .cast<Map<String, Object?>>();
      final entry = drafts.singleWhere((d) => d['path'] == journeyPath);
      expect(entry['new'], ['**Then** the user is in.']);
      expect(entry['dropped'], isEmpty);
    }, skip: skipGit);
  });

  group('the dropped and new lists of the walk and the dry run', () {
    const approvedFeature =
        '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\n'
        'Kept sentence. Dropped sentence. Moved sentence.\n';
    const draftFeature =
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\n\n'
        'Kept sentence. Added sentence.\n';

    /// A repository whose newest commit holds [approvedFeature] approved and
    /// the untyped `d01_context.md`, then edits them to the draft.
    Future<Directory> editedRepo() async {
      final root = await writeWriteProject(
        extra: {'docs/$signupFeature': approvedFeature},
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, signupFeature).writeAsStringSync(draftFeature);
      docFile(
        root,
        'prds/d01_context.md',
      ).writeAsStringSync('# Context\n\n## Features\nMoved sentence.\n');
      commitAll(root, 'edited as a draft');
      return root;
    }

    test('the walk and the dry run print the same counts and lists for one '
        'draft', () async {
      final root = await editedRepo();
      final out = StringBuffer();

      final dry = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      ).text;
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['q']),
          out: out,
          generators: noGenerators,
        ),
      );

      final dryFirst = dry.substring(0, dry.indexOf('### Draft 2/2'));
      final view = dryFirst.substring(0, dryFirst.length - 1);
      expect(view, contains('| dropped | 1 sentence dropped |\n'));
      expect(view, contains('| new     | 1 sentence new |\n'));
      expect(
        view,
        endsWith(
          '\n```\n\nDropped sentences:\n- Dropped sentence.\n\n'
          'New sentences:\n- Added sentence.\n',
        ),
      );
      expect(out.toString(), '$view$_prompt');
    }, skip: skipGit);

    test('a draft edited while the prompt waits shows again with the sentences '
        'its new text drops', () async {
      final root = await editedRepo();
      final out = StringBuffer();
      var calls = 0;
      String? answer() {
        if (calls++ == 0) {
          docFile(root, signupFeature).writeAsStringSync(
            '---\ndraft: true\n---\n\n# Signup\n\n## Problem\n\n'
            'Added sentence.\n',
          );
          return 'y';
        }
        return 'q';
      }

      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answer,
          out: out,
          generators: noGenerators,
        ),
      );

      final views = out.toString().split('### Draft 1/2 · Signup\n');
      expect(views, hasLength(3));
      expect(views[1], contains('Dropped sentences:\n- Dropped sentence.\n'));
      expect(views[1], isNot(contains('- Kept sentence.')));
      expect(
        views[2],
        contains('Dropped sentences:\n- Kept sentence.\n- Dropped sentence.\n'),
      );
    }, skip: skipGit);

    test('a sentence moved to another draft of the run is neither dropped nor '
        'new, and the other draft counts what it adds', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature':
              '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\n'
              'Users create an account. Collects the email.\n',
          'docs/$signupArch':
              '---\ndraft: true\n---\n\n# Signup architecture\n\n## Components\n\n'
              '| Component | Responsibility |\n|---|---|\n'
              '| Signup form | Collects the email. |\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, signupFeature).writeAsStringSync(
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\n\n'
        'Users create an account.\n',
      );
      commitAll(root, 'edited as a draft');

      final views = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      ).text.split('### Draft 2/2');

      expect(views[0], contains('| dropped | 0 sentences dropped |\n'));
      expect(views[0], contains('| new     | 0 sentences new |\n'));
      expect(views[0], isNot(contains('sentences:')));
      expect(views[1], contains('| new     | 3 sentences new |\n'));
      expect(
        views[1],
        endsWith(
          'New sentences:\n- Component\n- Responsibility\n- Signup form\n',
        ),
      );
    }, skip: skipGit);

    test('a draft with no approved copy has no dropped sentence and every one '
        'new', () async {
      final root = await writeWriteProject();

      final view = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      ).text.split('### Draft 2/2').first;

      expect(view, contains('| old     | unknown: git cannot answer |\n'));
      expect(view, contains('| dropped | 0 sentences dropped |\n'));
      expect(view, contains('| new     | 1 sentence new |\n'));
      expect(view, endsWith('New sentences:\n- Users create an account.\n\n'));
    });
  });

  group('JSON', () {
    const kept = 'Users create an account.';

    /// Commits `signup` as an approved doc, then as an edited draft whose
    /// title is [title] and whose Problem drops one sentence and adds one.
    Future<Directory> repoWithEditedSignup({String title = 'Signup'}) async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature':
              '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\n'
              '$kept Users stay signed in.\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, signupFeature).writeAsStringSync(
        '---\ndraft: true\n---\n\n# $title\n\n## Problem\n\n'
        '$kept Users sign up.\n',
      );
      commitAll(root, 'edited as a draft');
      return root;
    }

    test('each draft in tree order with its name, hash, lookup, '
        'and sentences, and the count', () async {
      final root = await repoWithEditedSignup();

      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      );

      final hash = baseHashOf(toLf(readDoc(root, signupFeature)));
      expect(answer.json, {
        'drafts': [
          {
            'doc': 'feature:signup',
            'path': signupFeature,
            'title': 'Signup',
            'status': 'planned',
            'base': hash,
            'lookup': 'found',
            'changes': 'problem',
            'dropped': ['Users stay signed in.'],
            'new': ['Users sign up.'],
          },
          containsPair('doc', 'architecture:signup'),
        ],
        'count': 2,
        'approveMode': 'ask',
        'rewritten': <Object>[],
        'deleted': <Object>[],
      });
      expect(answer.text, contains('| hash    | `$hash` |'));
    }, skip: skipGit);

    test('a draft with two changed units gives one changes string of both, '
        'joined by a comma and a space', () async {
      final root = await repoWithEditedSignup(title: 'Sign up');

      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      );

      final drafts = answer.json['drafts']! as List<Object>;
      expect((drafts.first as Map)['changes'], 'title, problem');
    }, skip: skipGit);

    test(
      'a moved draft names its old path relative to the docs root, as path is',
      () async {
        const body =
            '# Signup\n\n## Problem\n\nUsers create an account.\n'
            'They confirm the email.\nThey pick a plan.\nThey land on a start '
            'page.\n';
        const movedPath = 'prds/features/f02_signup_flow/FEATURE.md';
        final root = await writeWriteProject(
          extra: {'docs/$signupFeature': '---\napproved: true\n---\n\n$body'},
        );
        expect(git(root, ['init', '-q']).exitCode, 0);
        expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
        commitAll(root, 'approved');
        docFile(root, signupFeature).deleteSync();
        docFile(root, movedPath).createSync(recursive: true);
        docFile(
          root,
          movedPath,
        ).writeAsStringSync('---\ndraft: true\n---\n\n${body}One more line.\n');
        commitAll(root, 'moved and drafted');

        final answer = writeIn(
          root,
          (s) => approveDryRun(s, generators: noGenerators),
        );

        final drafts = (answer.json['drafts']! as List)
            .cast<Map<String, Object?>>();
        final moved = drafts.singleWhere((d) => d['path'] == movedPath);
        expect(moved, containsPair('renamedFrom', signupFeature));
        expect(answer.text, contains('renamed from `docs/$signupFeature`'));
      },
      skip: skipGit,
    );

    test('a draft with no approved copy is a whole doc and has no '
        'renamedFrom', () async {
      final root = await writeWriteProject();

      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ),
      );

      final drafts = answer.json['drafts']! as List<Object>;
      expect(drafts.first, containsPair('lookup', 'unknown'));
      expect(drafts.first, containsPair('changes', 'whole doc'));
      expect(drafts.first, containsPair('dropped', <String>[]));
      expect(drafts.first, containsPair('new', [kept]));
      expect(drafts.first, isNot(contains('renamedFrom')));
    });
  });

  group('the tree docs the view reads', () {
    const dropped = 'Dropped sentence.';
    const moved = 'Moved sentence.';

    /// Makes the untyped `d01_context.md` unreadable by putting a folder in
    /// its place; the session has indexed it already.
    void makeUnreadable(Directory root) {
      final file = docFile(root, 'prds/d01_context.md')..deleteSync();
      Directory(file.path).createSync();
    }

    Future<Directory> repoWithMovedSentence() async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature':
              '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\n'
              'Kept sentence. $dropped $moved\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, signupFeature).writeAsStringSync(
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\n\nKept sentence.\n',
      );
      docFile(
        root,
        'prds/d01_context.md',
      ).writeAsStringSync('# Context\n\n## Features\n$moved\n');
      commitAll(root, 'edited as a draft');
      return root;
    }

    test('a dry run with no draft waiting reads no tree doc', () async {
      final root = await writeWriteProject();

      final text = writeIn(root, (s) {
        makeUnreadable(root);
        return approveDryRun(
          s,
          names: ['user_story:login/sign_out'],
          generators: noGenerators,
        ).text;
      });

      expect(text, 'no draft waits for approval\n');
    });

    test('a walk with no draft waiting reads no tree doc', () async {
      final root = await writeWriteProject();
      final out = StringBuffer();

      writeIn(root, (s) {
        makeUnreadable(root);
        approveDrafts(
          s,
          names: ['user_story:login/sign_out'],
          readLine: answers(['q']),
          out: out,
          generators: noGenerators,
        );
      });

      expect(out.toString(), 'no draft waits for approval\n');
    });

    test('a tree doc deleted after indexing reads empty, so what it held '
        'shows dropped', () async {
      final root = await repoWithMovedSentence();

      final view = writeIn(root, (s) {
        docFile(root, 'prds/d01_context.md').deleteSync();
        return approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ).text;
      });

      expect(view, contains('Dropped sentences:\n- $dropped\n- $moved\n'));
    }, skip: skipGit);

    test(
      'an unreadable tree doc refuses the dry run before any view',
      () async {
        final root = await writeWriteProject();

        expect(
          () => writeIn(root, (s) {
            makeUnreadable(root);
            return approveDryRun(
              s,
              names: ['feature:signup'],
              generators: noGenerators,
            );
          }),
          throwsA(
            isA<RenderFault>().having(
              (fault) => fault.code,
              'code',
              RenderFaultCode.outputNotWritable,
            ),
          ),
        );
      },
    );

    test('an unreadable tree doc refuses the walk before any view', () async {
      final root = await writeWriteProject();
      final out = StringBuffer();

      expect(
        () => writeIn(root, (s) {
          makeUnreadable(root);
          approveDrafts(
            s,
            names: ['feature:signup'],
            readLine: answers(['q']),
            out: out,
            generators: noGenerators,
          );
        }),
        throwsA(
          isA<RenderFault>().having(
            (fault) => fault.code,
            'code',
            RenderFaultCode.outputNotWritable,
          ),
        ),
      );
      expect(out.toString(), isEmpty);
    });
  });

  group('approve with two code targets', () {
    const draft = '---\ndraft: true\n---\n\n# Login architecture\n';

    Future<Directory> twinDrafts() => writeTwinProject(
      extra: {
        'docs/$flutterArchitecture': draft,
        'docs/$jasprArchitecture': draft,
      },
    );

    String walked(Directory root, {String? codeTarget}) => writeIn(
      root,
      (s) => approveDryRun(
        s,
        codeTarget: codeTarget,
        generators: noGenerators,
      ).text,
    );

    test('a walk keeps both twins without --target and the shared docs and one target with it', () async {
      final root = await twinDrafts();
      final all = walked(root);
      expect(all, contains('`docs/$flutterArchitecture`'));
      expect(all, contains('`docs/$jasprArchitecture`'));
      final jaspr = walked(root, codeTarget: 'jaspr');
      expect(jaspr, contains('`docs/$jasprArchitecture`'));
      expect(jaspr, isNot(contains(flutterArchitecture)));
    });

    test('a twin doc that tracks no status keeps no status row and no statusByTarget', () async {
      final root = await twinDrafts();
      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['architecture:login'],
          generators: noGenerators,
        ),
      );
      expect(answer.text, isNot(contains('| status')));
      for (final draft in answer.json['drafts']! as List) {
        final json = draft as Map;
        expect(json.containsKey('status'), isFalse);
        expect(json.containsKey('statusByTarget'), isFalse);
      }
    });

    test('the dry-run JSON names a shared typed name by its DocPath', () async {
      final root = await writeTwinProject(
        extra: {
          'docs/$flutterArchitecture': draft,
          'docs/$jasprArchitecture': draft,
          ...check.edit(check.loginStory, [
            ('goals:\n', 'draft: true\ngoals:\n'),
          ]),
        },
      );
      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['architecture:login', 'user_story:login/email_login'],
          generators: noGenerators,
        ),
      );
      expect(
        [
          for (final draft in answer.json['drafts']! as List)
            (draft as Map)['doc'],
        ],
        unorderedEquals([
          flutterArchitecture,
          jasprArchitecture,
          'user_story:login/email_login',
        ]),
      );
    });

    test(
      'a walk of a named doc under --target keeps that target twin only',
      () async {
        final root = await twinDrafts();
        final answer = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['architecture:login'],
            codeTarget: 'flutter',
            generators: noGenerators,
          ),
        );
        expect(answer.text, contains('`docs/$flutterArchitecture`'));
        expect(answer.text, isNot(contains(jasprArchitecture)));
        expect(answer.json['count'], 1);
      },
    );

    test(
      'y on the jaspr twin approves it and leaves the flutter twin a draft',
      () async {
        final root = await twinDrafts();
        final out = StringBuffer();
        writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['architecture:login'],
            codeTarget: 'jaspr',
            readLine: answers(['y']),
            out: out,
            generators: noGenerators,
          ),
        );
        expect(
          readDoc(root, jasprArchitecture),
          isNot(contains('draft: true')),
        );
        expect(
          readDoc(root, jasprArchitecture),
          matches(RegExp('approved: "[0-9a-f]{12}"')),
        );
        expect(readDoc(root, flutterArchitecture), contains('draft: true'));
      },
    );

    test(
      '--yes with --target approves the named twin by its hash only',
      () async {
        final root = await twinDrafts();
        final hash = getDoc(root, jasprArchitecture)['base']! as String;
        final answer = writeIn(
          root,
          (s) => approveNamed(
            s,
            [SeenDraft(name: 'architecture:login', hash: hash)],
            codeTarget: 'jaspr',
            generators: noGenerators,
          ),
        );
        expect(answer.text, 'approved $jasprArchitecture\n');
        expect(answer.json['approved'], [jasprArchitecture]);
        expect(
          readDoc(root, jasprArchitecture),
          isNot(contains('draft: true')),
        );
        expect(readDoc(root, flutterArchitecture), contains('draft: true'));
      },
    );

    test('a twin changed since its hash was taken is named by its DocPath in the message and the run line', () async {
      final root = await twinDrafts();
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(
            s,
            [const SeenDraft(name: 'architecture:login', hash: 'stale')],
            codeTarget: 'jaspr',
            generators: noGenerators,
          ),
        ),
        throwsA(
          isA<WriteFault>()
              .having(
                (f) => f.message,
                'message',
                'changed since their hash was taken: $jasprArchitecture; '
                    'approve each with its new hash',
              )
              .having((f) => f.run, 'run', [
                'specstone get $jasprArchitecture --json',
              ]),
        ),
      );
    });

    test('--yes on a name two targets share, with no --target, is argument_invalid listing both docs and approves nothing', () async {
      final root = await twinDrafts();
      final before = [
        readDoc(root, flutterArchitecture),
        readDoc(root, jasprArchitecture),
      ];
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, [
            const SeenDraft(name: 'architecture:login', hash: 'x'),
          ], generators: noGenerators),
        ),
        throwsA(
          isA<IndexFault>()
              .having((f) => f.code, 'code', IndexFaultCode.argumentInvalid)
              .having(
                (f) => f.message,
                'message',
                'architecture:login names 2 docs: '
                    '$flutterArchitecture, $jasprArchitecture',
              ),
        ),
      );
      expect([
        readDoc(root, flutterArchitecture),
        readDoc(root, jasprArchitecture),
      ], before);
    });

    test('a --target the project does not name is argument_invalid', () async {
      final root = await twinDrafts();
      expect(
        () => walked(root, codeTarget: 'dart'),
        throwsA(
          isA<IndexFault>().having(
            (f) => f.code,
            'code',
            IndexFaultCode.argumentInvalid,
          ),
        ),
      );
    });

    test(
      'the status row of a story draft reads its record in the --target given',
      () async {
        String record(String status) =>
            '---\nstatuses:\n  - email_login:$status\n---\n\n# Record\n';
        final root = await writeTwinProject(
          extra: {
            ...check.edit(check.loginStory, [
              ('goals:\n', 'draft: true\ngoals:\n'),
            ]),
            '.specstone/records/flutter/f01_login/IMPLEMENTATION.md': record(
              'implemented',
            ),
            '.specstone/records/jaspr/f01_login/IMPLEMENTATION.md': record(
              'planned',
            ),
          },
        );
        Object? statusUnder(String target) {
          final answer = writeIn(
            root,
            (s) => approveDryRun(
              s,
              names: ['user_story:login/email_login'],
              codeTarget: target,
              generators: noGenerators,
            ),
          );
          return ((answer.json['drafts']! as List).single as Map)['status'];
        }

        expect(statusUnder('flutter'), 'implemented');
        expect(statusUnder('jaspr'), 'planned');
      },
    );

    test('the status row shows each target status with no --target', () async {
      final root = await writeTwinProject(
        extra: {
          ...check.edit(check.loginStory, [
            ('goals:\n', 'draft: true\ngoals:\n'),
          ]),
          '.specstone/records/flutter/f01_login/IMPLEMENTATION.md':
              _unstampedRecord('email_login:implemented'),
        },
      );

      final answer = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['user_story:login/email_login'],
          generators: noGenerators,
        ),
      );

      expect(
        answer.text,
        contains('| status  | `flutter implemented · jaspr planned` |'),
      );
      final draft = (answer.json['drafts']! as List).single as Map;
      expect(draft.containsKey('status'), isFalse);
      final byTarget = draft['statusByTarget']! as Map;
      expect(byTarget.keys.toList(), ['flutter', 'jaspr']);
      expect(byTarget['flutter'], 'implemented');
      expect(byTarget['jaspr'], 'planned');
    });

    test(
      'one target and a given --target keep one status row and key',
      () async {
        final oneTarget = await check.writeCheckProject(
          extra: {
            ...check.edit(check.loginStory, [
              ('goals:\n', 'draft: true\ngoals:\n'),
            ]),
          },
        );
        final answer = writeIn(
          oneTarget,
          (s) => approveDryRun(
            s,
            names: ['user_story:login/email_login'],
            generators: noGenerators,
          ),
        );
        expect(answer.text, contains('| status  | `implemented` |'));
        expect(
          ((answer.json['drafts']! as List).single as Map)['status'],
          'implemented',
        );

        final twinRoot = await writeTwinProject(
          extra: {
            ...check.edit(check.loginStory, [
              ('goals:\n', 'draft: true\ngoals:\n'),
            ]),
            '.specstone/records/flutter/f01_login/IMPLEMENTATION.md':
                _unstampedRecord('email_login:implemented'),
          },
        );
        final twinAnswer = writeIn(
          twinRoot,
          (s) => approveDryRun(
            s,
            names: ['user_story:login/email_login'],
            codeTarget: 'flutter',
            generators: noGenerators,
          ),
        );
        expect(twinAnswer.text, contains('| status  | `implemented` |'));
        final twin = (twinAnswer.json['drafts']! as List).single as Map;
        expect(twin['status'], 'implemented');
        expect(twin.containsKey('statusByTarget'), isFalse);
      },
    );
  });

  group('a record status and the approval hash', () {
    const from = 'email_login/check_password:implemented';
    const to = 'email_login/check_password:planned';

    /// Writes the fixture project with its record a draft and approves the
    /// record.
    Future<Directory> approvedRecord() async {
      final root = await check.writeCheckProject(
        extra: check.edit(check.loginRecord, [
          ('statuses:\n', 'draft: true\nstatuses:\n'),
        ]),
      );
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          readLine: answers(['y']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      return root;
    }

    String approvedValue(Directory root) =>
        RegExp('approved: "([0-9a-f]{12})"')
            .firstMatch(readDoc(root, check.loginRecord))![1]!;

    bool walksRecord(Directory root) => writeIn(
      root,
      (s) => approveDryRun(
        s,
        generators: noGenerators,
      ).text.contains('`${check.loginRecord}`'),
    );

    test('the index stores the hash approve writes, and a statuses set compares by it', () async {
      final root = await approvedRecord();
      expect(readDoc(root, check.loginRecord), isNot(contains('draft')));
      final written = approvedValue(root);
      writeIn(root, (s) {
        expect(s.index.at(check.loginRecord)!.approvalHash, written);
        expect(
          approvalHashOf(
            toLf(readDoc(root, check.loginRecord)),
            s.docTypeAt(check.loginRecord),
          ),
          written,
        );
      });
      expect(walksRecord(root), isFalse);

      final base = writeIn(root, (s) {
        final docs =
            answerGet(s.index, [check.loginRecord]).json['docs']! as List;
        final bases = (docs.single as Map)['bases']! as Map;
        return (bases['fields']! as Map)['statuses']! as String;
      });
      final status = writeIn(
        root,
        (s) => answerSet(
          s,
          SetRequest.parse('implementation:login@$base', field: 'statuses'),
          "- 'email_login:implemented'\n- '$to'\n",
          generators: noGenerators,
        ),
      );

      expect(((status.json['docs']! as List).single as Map)['draft'], false);
      expect(approvedValue(root), written);
      expect(walksRecord(root), isFalse);
    });

    test('a status edited by hand leaves the record unwalked', () async {
      final root = await approvedRecord();
      final file = docFile(root, check.loginRecord);
      final text = file.readAsStringSync();
      expect(text, contains(from));
      file.writeAsStringSync(text.replaceFirst(from, to));

      expect(walksRecord(root), isFalse);
    });
  });

  group('approve edge cases of the walk, the named call, and the views', () {
    /// The draft at [address] with the hash `get --json` prints as base.
    SeenDraft seenAt(Directory root, String address) => SeenDraft(
      name: address,
      hash: getDoc(root, address)['base']! as String,
    );

    String fieldBaseOf(Directory root, String address, String field) =>
        ((getDoc(root, address)['bases']! as Map)['fields']! as Map)[field]!
            as String;

    Matcher isWriteFault(WriteFaultCode code, int exitStatus) => throwsA(
      isA<WriteFault>()
          .having((f) => f.code, 'code', code)
          .having((f) => f.exitStatus, 'exitStatus', exitStatus),
    );

    test('an approved value written by y survives a section edit, and a set of the field is refused', () async {
      final root = await writeWriteProject();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['y', 'q']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      final written = RegExp('approved: "[0-9a-f]{12}"')
          .firstMatch(readDoc(root, signupFeature))![0]!;

      final base = getDoc(root, 'feature:signup#problem')['base']! as String;
      writeIn(
        root,
        (s) => answerSet(
          s,
          SetRequest.parse('feature:signup#problem@$base'),
          'Users sign up.\n',
          generators: noGenerators,
        ),
      );
      expect(readDoc(root, signupFeature), contains('$written\n'));
      expect(readDoc(root, signupFeature), contains('Users sign up.'));

      final before = readDoc(root, signupFeature);
      expect(
        () => writeIn(
          root,
          (s) => answerSet(
            s,
            SetRequest.parse(
              'feature:signup@$emptyBaseHash',
              field: 'approved',
            ),
            '',
            generators: noGenerators,
          ),
        ),
        isWriteFault(WriteFaultCode.fieldNotWritable, 64),
      );
      expect(readDoc(root, signupFeature), before);
    });

    test('a covers write leaves an approved record out of the walk', () async {
      final root = await writeWriteProject(extra: loginRecordFile);
      expect(walksDoc(root, loginRecordPath), isFalse);
      writeIn(
        root,
        (s) => answerSet(
          s,
          SetRequest.parse(
            'implementation:login@${fieldBaseOf(root, 'implementation:login', 'covers')}',
            field: 'covers',
          ),
          '- app/lib/src/login/\n- app/lib/src/other/\n',
          generators: noGenerators,
        ),
      );
      expect(
        readDoc(root, loginRecordPath),
        contains('  - app/lib/src/other/\n'),
      );
      expect(walksDoc(root, loginRecordPath), isFalse);
    });

    test('a write of a record code path or tests leaves an approved record out of the walk', () async {
      final root = await check.writeCheckProject(
        extra: check.edit(check.loginRecord, [
          ('statuses:\n', 'draft: true\nstatuses:\n'),
        ]),
      );
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          readLine: answers(['y']),
          out: StringBuffer(),
          generators: noGenerators,
        ),
      );
      bool walksRecord() => writeIn(
        root,
        (s) => approveDryRun(
          s,
          generators: noGenerators,
        ).text.contains('`${check.loginRecord}`'),
      );
      expect(readDoc(root, check.loginRecord), contains('approved: "'));
      expect(walksRecord(), isFalse);

      for (final (field, value) in [
        (
          'implements',
          "- 'email_login:app/lib/login.dart:SignInPage'\n"
              "- 'email_login/check_password:app/lib/login.dart:signIn'\n",
        ),
        (
          'tests',
          "- 'email_login/check_password:app/lib/login.dart'\n"
              "- 'email_login:app/lib/login.dart'\n",
        ),
      ]) {
        writeIn(
          root,
          (s) => answerSet(
            s,
            SetRequest.parse(
              'implementation:login@${fieldBaseOf(root, 'implementation:login', field)}',
              field: field,
            ),
            value,
            generators: noGenerators,
          ),
        );
        expect(
          readDoc(root, check.loginRecord),
          contains(value.split('\n')[0]),
        );
        expect(walksRecord(), isFalse);
      }
    });

    test('a refreshed generated block leaves an approved doc out of the walk, and a changed sentence beside it puts it back in', () async {
      final block = generatedOpenMarker('feature_catalog');
      final root = await writeWriteProject();
      final file = docFile(root, featuresIndex);
      final approved = file.readAsStringSync();
      expect(walksDoc(root, featuresIndex), isFalse);

      file.writeAsStringSync('$approved\n$block\nfirst\n$generatedEndMarker\n');
      expect(walksDoc(root, featuresIndex), isFalse);
      file.writeAsStringSync(
        '$approved\n$block\nsecond\n$generatedEndMarker\n',
      );
      expect(walksDoc(root, featuresIndex), isFalse);

      file.writeAsStringSync(
        '${approved.replaceFirst('## Systems', '## Products')}\n'
        '$block\nsecond\n$generatedEndMarker\n',
      );
      expect(walksDoc(root, featuresIndex), isTrue);
    });

    test('y on a draft whose file was swapped for a link out of the project is refused, and the earlier approval stays', () async {
      final root = await writeWriteProject();
      final outside = Directory.systemTemp.createTempSync('approve_outside_');
      addTearDown(() => outside.deleteSync(recursive: true));
      final copy = File('${outside.path}/doc.md');
      var calls = 0;
      String? answer() {
        if (calls++ == 1) {
          copy.writeAsStringSync(readDoc(root, signupArch));
          docFile(root, signupArch).deleteSync();
          Link(docFile(root, signupArch).path).createSync(copy.path);
        }
        return 'y';
      }

      expect(
        () => writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['signup'],
            readLine: answer,
            out: StringBuffer(),
            generators: noGenerators,
          ),
        ),
        throwsA(
          isA<RenderFault>()
              .having((f) => f.code, 'code', RenderFaultCode.outputNotWritable)
              .having((f) => f.exitStatus, 'exitStatus', 73)
              .having(
                (f) => f.message,
                'message',
                'cannot write docs/$signupArch: it leads outside the project',
              ),
        ),
      );
      expect(readDoc(root, signupFeature), contains('approved: "'));
      expect(copy.readAsStringSync(), contains('draft: true'));
    }, skip: Platform.isWindows ? 'a link needs a privilege on Windows' : null);

    test('a walk with no name takes every typed draft in tree order', () async {
      final root = await writeWriteProject();
      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          readLine: answers(List.filled(12, 'n')),
          out: out,
          generators: noGenerators,
        ),
      );
      final shown = out.toString();
      final order = [
        story1,
        fr12,
        story3,
        fr31,
        fr32,
        signupFeature,
        antiPersona,
        persona,
        signupArch,
      ];
      final positions = [
        for (final path in order) shown.indexOf('`docs/$path`\n'),
      ];
      expect(positions, everyElement(isNonNegative));
      expect([...positions]..sort(), positions);
      expect(_prompt.allMatches(shown), hasLength(order.length));
    });

    test('a doc whose frontmatter is not valid YAML is never walked or compared, named or not, and check reports it', () async {
      for (final marks in [
        'draft: true\n',
        'approved: "000000000000"\n',
        'draft: true\napproved: "000000000000"\n',
      ]) {
        final root = await writeWriteProject(
          without: {'docs/$signupArch'},
          extra: {
            'docs/$signupFeature':
                '---\n${marks}status: [planned\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
          },
        );
        final answer = writeIn(
          root,
          (s) => approveDryRun(
            s,
            names: ['feature:signup'],
            generators: noGenerators,
          ),
        );
        expect(answer.text, 'no draft waits for approval\n', reason: marks);
        final out = StringBuffer();
        writeIn(
          root,
          (s) => approveDrafts(
            s,
            names: ['feature:signup'],
            readLine: answers(['y']),
            out: out,
            generators: noGenerators,
          ),
        );
        expect(out.toString(), 'no draft waits for approval\n', reason: marks);
        expect(readDoc(root, signupFeature), contains(marks));
        final report = await check.checkOf(root, docPath: signupFeature);
        final kinds = [
          for (final f in report.findings)
            if (f.path == signupFeature) f.kind,
        ];
        expect(kinds, contains(FindingKind.frontmatterInvalid), reason: marks);
        expect(kinds, isNot(contains(FindingKind.approvalStale)));
      }
    });

    test('a named draft deleted before the lock is base_mismatch, exit 75, and nothing is approved', () async {
      final root = await writeWriteProject();
      final drafts = [
        seenAt(root, 'feature:signup'),
        seenAt(root, 'architecture:signup'),
      ];
      final featureBefore = readDoc(root, signupFeature);
      expect(
        () => writeIn(root, (s) {
          docFile(root, signupArch).deleteSync();
          return approveNamed(s, drafts, generators: noGenerators);
        }),
        throwsA(
          isA<WriteFault>()
              .having((f) => f.code, 'code', WriteFaultCode.baseMismatch)
              .having((f) => f.exitStatus, 'exitStatus', 75)
              .having((f) => f.file, 'file', signupArch)
              .having(
                (f) => f.message,
                'message',
                'changed since their hash was taken: architecture:signup; '
                    'approve each with its new hash',
              )
              .having((f) => f.run, 'run', isEmpty),
        ),
      );
      expect(readDoc(root, signupFeature), featureBefore);
    });

    test(
      'a feature named while its stories are drafts approves only the feature',
      () async {
        final root = await writeWriteProject(
          extra: {
            'docs/$loginFeature': '---\ndraft: true\n---\n\n# Login\n\n## Problem\n\nUsers sign in.\n',
          },
        );
        final answer = writeIn(
          root,
          (s) => approveNamed(s, [
            seenAt(root, 'feature:login'),
          ], generators: noGenerators),
        );
        expect(answer.text, 'approved feature:login\n');
        expect(readDoc(root, loginFeature), contains('approved: "'));
        expect(readDoc(root, loginFeature), isNot(contains('draft: true')));
        for (final story in [story1, story3]) {
          expect(readDoc(root, story), contains('draft: true'));
          expect(readDoc(root, story), isNot(contains('approved: "')));
        }
      },
    );

    test('the same draft named twice is approved once, and a stale hash among its names refuses the call', () async {
      final root = await writeWriteProject();
      final hash = seenAt(root, 'feature:signup').hash;
      final answer = writeIn(
        root,
        (s) => approveNamed(s, [
          SeenDraft(name: 'feature:signup', hash: hash),
          SeenDraft(name: 'feature:signup', hash: hash),
        ], generators: noGenerators),
      );
      expect(answer.text, 'approved feature:signup\n');
      expect(answer.json, {
        'approved': ['feature:signup'],
        'rewritten': <Object>[],
        'deleted': <Object>[],
      });

      final other = await writeWriteProject();
      final before = readDoc(other, signupFeature);
      expect(
        () => writeIn(
          other,
          (s) => approveNamed(s, [
            seenAt(other, 'feature:signup'),
            const SeenDraft(name: 'feature:signup', hash: '000000000000'),
          ], generators: noGenerators),
        ),
        isWriteFault(WriteFaultCode.baseMismatch, 75),
      );
      expect(readDoc(other, signupFeature), before);
    });

    test('a named call with the write lock held past the busy timeout is index_busy, exit 75, and nothing is approved', () async {
      final root = await writeWriteProject();
      final drafts = [
        seenAt(root, 'feature:signup'),
        seenAt(root, 'architecture:signup'),
      ];
      writeIn(root, (_) {});
      final other = sqlite3.open('${root.path}/.specstone/index.sqlite');
      addTearDown(other.close);
      final before = [readDoc(root, signupFeature), readDoc(root, signupArch)];
      expect(
        () => writeIn(root, (s) {
          other.execute('BEGIN IMMEDIATE');
          return approveNamed(s, drafts, generators: noGenerators);
        }, busyTimeout: const Duration(milliseconds: 200)),
        throwsA(
          isA<IndexFault>().having((f) => f.exitStatus, 'exitStatus', 75),
        ),
      );
      expect([readDoc(root, signupFeature), readDoc(root, signupArch)], before);
    });

    test('a named doc whose frontmatter is not valid YAML is draft_not_found, exit 65, and nothing is approved', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature': '---\ndraft: true\nstatus: [planned\n---\n\n# Signup\n\n## Problem\n\nUsers create an account.\n',
        },
      );
      final archBefore = readDoc(root, signupArch);
      final featureBefore = readDoc(root, signupFeature);
      final hash = seenAt(root, 'architecture:signup').hash;
      expect(
        () => writeIn(
          root,
          (s) => approveNamed(s, [
            SeenDraft(name: 'architecture:signup', hash: hash),
            SeenDraft(name: 'feature:signup', hash: hash),
          ], generators: noGenerators),
        ),
        throwsA(
          isA<WriteFault>()
              .having((f) => f.code, 'code', WriteFaultCode.draftNotFound)
              .having((f) => f.exitStatus, 'exitStatus', 65)
              .having(
                (f) => f.message,
                'message',
                'feature:signup is no draft waiting for approval',
              ),
        ),
      );
      expect(readDoc(root, signupArch), archBefore);
      expect(readDoc(root, signupFeature), featureBefore);
    });

    test('a dry run with several names prints the union of their drafts in tree order, each once', () async {
      final root = await writeWriteProject();
      final shown = writeIn(
        root,
        (s) => approveDryRun(
          s,
          names: ['feature:signup', 'user_story:login/reset_password', 'login'],
          generators: noGenerators,
        ),
      ).text;
      final order = [
        story1,
        fr12,
        story3,
        fr31,
        fr32,
        signupFeature,
        signupArch,
      ];
      final positions = [
        for (final path in order) shown.indexOf('`docs/$path`\n'),
      ];
      expect(positions, everyElement(isNonNegative));
      expect([...positions]..sort(), positions);
      for (final path in order) {
        expect('`docs/$path`\n'.allMatches(shown), hasLength(1), reason: path);
      }
      expect('### Draft '.allMatches(shown), hasLength(order.length));
    });

    test('a dry run with nothing to replay or refresh runs while another call holds the write lock', () async {
      final root = await writeWriteProject();
      writeIn(root, (_) {});
      final other = sqlite3.open('${root.path}/.specstone/index.sqlite');
      addTearDown(other.close);
      final before = readDoc(root, signupFeature);
      final text = writeIn(root, (s) {
        other.execute('BEGIN IMMEDIATE');
        return approveDryRun(
          s,
          names: ['feature:signup'],
          generators: noGenerators,
        ).text;
      }, busyTimeout: const Duration(milliseconds: 200));
      expect(text, contains('### Draft 1/2 · Signup\n'));
      expect(readDoc(root, signupFeature), before);
    });

    test('the walk holds the approved copy of each draft it shows, so a sentence moved between two shown drafts counts as neither dropped nor new', () async {
      final root = await writeWriteProject(
        extra: {
          'docs/$signupFeature':
              '---\napproved: true\n---\n\n# Signup\n\n## Problem\n\n'
              'Users create an account. Collects the email.\n',
          'docs/$signupArch':
              '---\ndraft: true\n---\n\n# Signup architecture\n\n## Components\n\n'
              '| Component | Responsibility |\n|---|---|\n'
              '| Signup form | Collects the email. |\n',
        },
      );
      expect(git(root, ['init', '-q']).exitCode, 0);
      expect(git(root, ['config', 'core.autocrlf', 'false']).exitCode, 0);
      commitAll(root, 'approved');
      docFile(root, signupFeature).writeAsStringSync(
        '---\ndraft: true\n---\n\n# Signup\n\n## Problem\n\n'
        'Users create an account.\n',
      );
      commitAll(root, 'edited as a draft');

      final out = StringBuffer();
      writeIn(
        root,
        (s) => approveDrafts(
          s,
          names: ['feature:signup'],
          readLine: answers(['n', 'n']),
          out: out,
          generators: noGenerators,
        ),
      );
      final views = out.toString().split('### Draft 2/2');

      expect(views[0], contains('| dropped | 0 sentences dropped |\n'));
      expect(views[0], contains('| new     | 0 sentences new |\n'));
      expect(views[0], isNot(contains('sentences:')));
      expect(views[1], contains('| new     | 3 sentences new |\n'));
      expect(
        views[1],
        contains(
          'New sentences:\n- Component\n- Responsibility\n- Signup form\n',
        ),
      );
    }, skip: skipGit);
  });
}

/// Returns a per-target record file for the twin project, written without an
/// approval stamp: the fixture's stamp helper skips a per-target path.
String _unstampedRecord(String entry) =>
    "---\nstatuses:\n  - '$entry'\n---\n\n# Login implementation\n";
