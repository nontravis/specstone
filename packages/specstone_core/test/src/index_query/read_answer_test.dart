import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/read_answer.dart';
import 'package:test/test.dart';

import '../../helpers/index_fixture.dart';
import '../../helpers/target_fixture.dart';

void main() {
  late DocIndex index;
  late IndexedDoc typed;
  late IndexedDoc untyped;
  setUpAll(() async {
    index = await indexWith();
    typed = index.resolve('feature:login').single;
    untyped = index.resolve('prds/d01_context.md').single;
  });

  const typedPath = 'prds/features/f01_login/FEATURE.md';
  const hash = 'abc123abc123';

  group('printedName', () {
    test(
      'a doc prints as <type>:<name>, and a twin of two targets as its DocPath',
      () async {
        expect(printedName(index, typed), 'feature:login');
        expect(printedName(index, untyped), 'prds/d01_context.md');
        expect(
          namingLine(index, typed, base: hash),
          '==> feature:login@$hash · $typedPath <==',
        );
        final session = openSession(await writeTwinProject());
        addTearDown(session.close);
        final twin = session.index.at(flutterArchitecture)!;
        expect(printedName(session.index, twin), flutterArchitecture);
        expect(
          namingLine(session.index, twin),
          '==> $flutterArchitecture · $flutterArchitecture <==',
        );
        expect(
          readNamingLine(namingLine(session.index, twin))!.path,
          flutterArchitecture,
        );
      },
    );
  });

  group('namingLine', () {
    test('a naming line carries its base as @<hash> on the name', () {
      expect(
        namingLine(index, typed, base: hash),
        '==> feature:login@$hash · $typedPath <==',
      );
      expect(
        namingLine(index, typed, sectionKey: 'problem', base: hash),
        '==> feature:login#problem@$hash · $typedPath#problem <==',
      );
      expect(namingLine(index, typed), isNot(contains('@')));
    });
    test('a section names <DocPath>#<key>, the lead #_lead', () {
      expect(
        namingLine(index, typed, sectionKey: 'problem', base: hash),
        '==> feature:login#problem@$hash · $typedPath#problem <==',
      );
      expect(
        namingLine(index, typed, sectionKey: '_lead', base: hash),
        '==> feature:login#_lead@$hash · $typedPath#_lead <==',
      );
    });
    test(
      'a field and the title follow the path, the base stays on the name',
      () {
        expect(
          namingLine(index, typed, fieldId: 'vision', base: hash),
          '==> feature:login@$hash · $typedPath · field vision <==',
        );
        expect(
          namingLine(index, typed, title: true, base: hash),
          '==> feature:login@$hash · $typedPath · title <==',
        );
      },
    );
    test('unchanged and summary close the line, after the path', () {
      expect(
        namingLine(index, typed, base: hash, unchanged: true),
        '==> feature:login@$hash · $typedPath · unchanged <==',
      );
      expect(
        namingLine(index, typed, unchanged: true),
        '==> feature:login · $typedPath · unchanged <==',
      );
      expect(
        namingLine(index, typed, summary: true),
        '==> feature:login · $typedPath · summary <==',
      );
    });
    test('a caller that passes no target prints as before', () {
      expect(namingLine(index, typed), '==> feature:login · $typedPath <==');
      expect(
        namingLine(index, untyped),
        '==> prds/d01_context.md · prds/d01_context.md <==',
      );
    });
    test('two targets at once fail an assert', () {
      expect(
        () =>
            namingLine(index, typed, sectionKey: 'problem', fieldId: 'vision'),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => namingLine(index, typed, fieldId: 'vision', title: true),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('readNamingLine', () {
    test('reads back each form namingLine writes', () {
      final cases = <(String, NamingLine)>[
        (
          namingLine(index, typed, base: hash),
          const NamingLine(path: typedPath, base: hash),
        ),
        (
          namingLine(index, typed, sectionKey: 'problem', base: hash),
          const NamingLine(path: '$typedPath#problem', base: hash),
        ),
        (
          namingLine(index, typed, sectionKey: '_lead', base: hash),
          const NamingLine(path: '$typedPath#_lead', base: hash),
        ),
        (
          namingLine(index, typed, fieldId: 'vision', base: hash),
          const NamingLine(path: typedPath, base: hash, fieldId: 'vision'),
        ),
        (
          namingLine(index, typed, title: true, base: hash),
          const NamingLine(path: typedPath, base: hash, isTitle: true),
        ),
        (
          namingLine(index, untyped, base: hash),
          const NamingLine(path: 'prds/d01_context.md', base: hash),
        ),
      ];
      for (final (line, expected) in cases) {
        final read = readNamingLine(line);
        expect(read, isNotNull, reason: line);
        expect(read!.path, expected.path, reason: line);
        expect(read.base, expected.base, reason: line);
        expect(read.fieldId, expected.fieldId, reason: line);
        expect(read.isTitle, expected.isTitle, reason: line);
      }
    });
    test('an unchanged or summary tail reads with base null', () {
      final unchanged = readNamingLine(
        namingLine(index, typed, base: hash, unchanged: true),
      );
      expect(unchanged!.path, typedPath);
      expect(unchanged.base, isNull);
      final summary = readNamingLine(namingLine(index, typed, summary: true));
      expect(summary!.path, typedPath);
      expect(summary.base, isNull);
    });
    test('a journey line and a guide line read with base null', () {
      final journey = readNamingLine(
        '==> journey:sign_in · prds/journeys/sign_in/JOURNEY.md <==',
      );
      expect(journey!.path, 'prds/journeys/sign_in/JOURNEY.md');
      expect(journey.base, isNull);
      final guide = readNamingLine('==> feature <==');
      expect(guide!.path, 'feature');
      expect(guide.base, isNull);
    });
    test('readNamingLine reads the path after a typed name at the first '
        'separator', () {
      expect(
        readNamingLine('==> feature:a · my · doc.md <==')!.path,
        'my · doc.md',
      );
      expect(
        readNamingLine('==> feature:login@$hash · $typedPath <==')!.path,
        typedPath,
      );
    });
    test('trailing spaces and tabs are dropped', () {
      final read = readNamingLine(
        '${namingLine(index, typed, base: hash)} \t ',
      );
      expect(read!.base, hash);
    });
    test('a line with a · base tail reads as no naming line', () {
      expect(readNamingLine('==> feature:a · p.md · base $hash <=='), isNull);
      expect(
        readNamingLine('==> feature:a · p.md · base $hash · unchanged <=='),
        isNull,
      );
      expect(hasOldBaseTail('==> feature:a · p.md · base $hash <=='), isTrue);
      expect(hasOldBaseTail('==> feature:a@$hash · p.md <=='), isFalse);
    });
    test('a removed part closes the line: new form reads its DocPath, old '
        'form reads as no naming line', () {
      final removed = readNamingLine(
        namingLine(index, typed, base: hash, removed: ['INV-4', 'ENG-42']),
      )!;
      expect(removed.path, typedPath);
      expect(removed.base, isNull);
      const old = '==> feature:a · p.md · base $hash · removed INV-4 <==';
      expect(readNamingLine(old), isNull);
      expect(hasOldBaseTail(old), isTrue);
    });
    test('readNamingLine reads the @<hash> base and the path after it', () {
      final whole = readNamingLine('==> feature:a@$hash · p.md <==')!;
      expect(whole.path, 'p.md');
      expect(whole.base, hash);
      final section = readNamingLine('==> feature:a#one@$hash · p.md#one <==')!;
      expect(section.path, 'p.md#one');
      expect(section.base, hash);
      final spacedName = readNamingLine(
        '==> prds/a · b.md#one@$hash · prds/a · b.md#one <==',
      )!;
      expect(spacedName.path, 'prds/a · b.md#one');
      expect(spacedName.base, hash);
      final short = readNamingLine('==> feature:a@abc · p.md <==')!;
      expect(short.path, 'p.md');
      expect(short.base, isNull);
    });
    test('an indented line and a line with no closing arrow read as none', () {
      expect(
        readNamingLine(' ${namingLine(index, typed, base: hash)}'),
        isNull,
      );
      expect(readNamingLine('==> feature:login · $typedPath'), isNull);
      expect(readNamingLine('feature:login · $typedPath <=='), isNull);
      expect(readNamingLine('==> <=='), isNull);
      expect(readNamingLine(''), isNull);
    });
    test(
      'a doc path or untyped name holding the separator reads back whole',
      () async {
        final spaced = await indexWith({'docs/prds/a · b.md': '# AB\n'});
        final untypedDoc = spaced.resolve('prds/a · b.md').single;
        const path = 'prds/a · b.md';
        expect(
          namingLine(spaced, untypedDoc, base: hash),
          '==> $path@$hash · $path <==',
        );
        final forms = <(String, NamingLine)>[
          (
            namingLine(spaced, untypedDoc, base: hash),
            const NamingLine(path: path, base: hash),
          ),
          (
            namingLine(spaced, untypedDoc, sectionKey: 'one', base: hash),
            const NamingLine(path: '$path#one', base: hash),
          ),
          (
            namingLine(spaced, untypedDoc, fieldId: 'vision', base: hash),
            const NamingLine(path: path, base: hash, fieldId: 'vision'),
          ),
          (
            namingLine(spaced, untypedDoc, title: true, base: hash),
            const NamingLine(path: path, base: hash, isTitle: true),
          ),
          (
            '==> feature:a@$hash · my · doc.md <==',
            const NamingLine(path: 'my · doc.md', base: hash),
          ),
          (
            '==> feature:a#one@$hash · my · doc.md#one · field vision <==',
            const NamingLine(
              path: 'my · doc.md#one',
              base: hash,
              fieldId: 'vision',
            ),
          ),
          (
            '==> feature:a@$hash · my · doc.md · title <==',
            const NamingLine(path: 'my · doc.md', base: hash, isTitle: true),
          ),
          (
            '==> feature:a@$hash · my · doc.md · unchanged <==',
            const NamingLine(path: 'my · doc.md'),
          ),
          (
            '==> feature:a · my · doc.md · summary <==',
            const NamingLine(path: 'my · doc.md'),
          ),
        ];
        for (final (line, expected) in forms) {
          final read = readNamingLine(line);
          expect(read, isNotNull, reason: line);
          expect(read!.path, expected.path, reason: line);
          expect(read.base, expected.base, reason: line);
          expect(read.fieldId, expected.fieldId, reason: line);
          expect(read.isTitle, expected.isTitle, reason: line);
        }
      },
    );
    test('a line whose path is empty reads as none', () {
      for (final bad in ['==>  <==', '==> a ·  <==', '==> feature:a ·  <==']) {
        expect(readNamingLine(bad), isNull, reason: bad);
      }
    });
    test('a hash of 11 or 13 characters, or upper-case hex, has no base', () {
      for (final bad in ['abc123abc12', 'abc123abc1234', 'ABC123ABC123']) {
        final read = readNamingLine(namingLine(index, typed, base: bad));
        expect(read, isNotNull, reason: bad);
        expect(read!.base, isNull, reason: bad);
        expect(read.path, typedPath, reason: bad);
      }
    });
  });

  group('hasNamingLineShape', () {
    test('a line opening with an arrow and closing with one has the shape', () {
      for (final line in [
        '==> feature:a@abc123abc123 · p.md <==',
        '==> feature:a@abc123abc123 · p.md<==',
        '==> feature:a@abc123abc123 · p.md <==\r',
        '==> feature:a@abc123abc123 · p.md <==\u00A0',
        '==> feature:a@abc123abc123 · p.md <== \t\u2003',
        '==><==',
        namingLine(index, typed, base: hash),
        '==> feature <==',
      ]) {
        expect(hasNamingLineShape(line), isTrue, reason: line);
      }
    });
    test('prose, an indented line, and a half-open line have none', () {
      for (final line in [
        '',
        '==>',
        '<==',
        '==> see below',
        'then <==',
        ' ==> a <==',
        'text ==> a <==',
        '=> a <=',
      ]) {
        expect(hasNamingLineShape(line), isFalse, reason: line);
      }
    });
  });
}
