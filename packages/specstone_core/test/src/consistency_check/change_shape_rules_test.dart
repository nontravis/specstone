import 'dart:io';

import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';

const _file = '.specstone/change_shapes.yaml';

Future<Directory> _project(String shapes) =>
    writeCheckProject(extra: {_file: shapes});

Future<List<Finding>> _findings(String shapes, FindingKind kind) async {
  final report = await checkOf(await _project(shapes));
  return [
    for (final f in report.findings)
      if (f.kind == kind) f,
  ];
}

void main() {
  test(
    'a touches path or when prefix that does not exist is a missing path',
    () async {
      final found = await _findings('''
shapes:
  - name: login
    when:
      - app/lib
      - nope/dir
    touches:
      - path: app/lib/login.dart
        do: edit
      - path: app/lib/gone.dart
        do: add
      - path: App/lib/login.dart
        do: edit
''', FindingKind.changeShapePathMissing);
      expect(
        [for (final f in found) (f.line, f.keys['shape'], f.keys['entry'])],
        [
          (5, 'login', 'nope/dir'),
          (9, 'login', 'app/lib/gone.dart'),
          (11, 'login', 'App/lib/login.dart'),
        ],
      );
      for (final f in found) {
        expect(f.path, _file);
        expect(f.name, isNull);
        expect(f.waitsFor, WaitsFor.owner);
      }
    },
  );

  test(
    'a path with a placeholder segment resolves its fixed folder part only',
    () async {
      final found = await _findings('''
shapes:
  - name: feature
    when:
      - app/lib
    touches:
      - path: app/lib/<feature>/x.dart
        do: add
      - path: nope/<feature>/x.dart
        do: add
''', FindingKind.changeShapePathMissing);
      expect(
        [for (final f in found) (f.line, f.keys['entry'])],
        [(8, 'nope/<feature>/x.dart')],
      );
    },
  );

  test(
    'an invalid shape is change_shape_invalid naming the shape and the key',
    () async {
      final found = await _findings('''
shapes:
  - name: nofiles
    when:
      - app/lib
  - name: 5
    when:
      - app/lib
    touches:
      - path: app/lib/login.dart
        do: edit
  - name: fine
    extra: ignored
    when:
      - app/lib
    touches:
      - path: app/lib/login.dart
        do: edit
''', FindingKind.changeShapeInvalid);
      expect(
        [for (final f in found) (f.line, f.keys['shape'], f.keys['key'])],
        [(2, 'nofiles', 'touches'), (5, 'shapes[1]', 'name')],
      );
      for (final f in found) {
        expect(f.path, _file);
        expect(f.waitsFor, WaitsFor.owner);
      }

      final broken = await _findings(
        'shapes: [\n',
        FindingKind.changeShapeInvalid,
      );
      expect(broken, hasLength(1));
      expect(broken.single.path, _file);
      expect(broken.single.keys.containsKey('shape'), isFalse);
      expect(broken.single.keys['key'], 'shapes');
      expect(broken.single.waitsFor, WaitsFor.owner);
    },
  );

  test('an absent change shapes file gives no change shape finding', () async {
    final report = await checkOf(await writeCheckProject());
    expect(
      spots(report, FindingKind.changeShapePathMissing) +
          spots(report, FindingKind.changeShapeInvalid),
      isEmpty,
    );
  });

  group('an edge form of an entry or the file', () {
    const head = 'shapes:\n  - name: s\n';
    const okWhen = '    when:\n      - app/lib\n';
    const okTouches =
        '    touches:\n      - path: app/lib/login.dart\n'
        '        do: edit\n';
    final missing = <String, (String, String)>{
      'a .. path is missing as written': (
        '$head$okWhen    touches:\n      - path: app/../app/lib/login.dart\n'
            '        do: edit\n',
        'app/../app/lib/login.dart',
      ),
      'a missing trailing-slash prefix is missing as written': (
        '$head    when:\n      - nope/\n$okTouches',
        'nope/',
      ),
    };
    for (final MapEntry(key: name, value: (text, entry)) in missing.entries) {
      test(name, () async {
        final found = await _findings(text, FindingKind.changeShapePathMissing);
        expect([for (final f in found) f.keys['entry']], [entry]);
      });
    }

    test('a .. path says it leaves the project root', () async {
      final found = await _findings(
        '$head$okWhen    touches:\n      - path: ../app/lib/login.dart\n'
        '        do: edit\n',
        FindingKind.changeShapePathMissing,
      );
      expect(found.single.message, contains('leaves the project root'));
    });

    test('an existing trailing-slash prefix gives no finding', () async {
      final found = await _findings(
        '$head    when:\n      - app/lib/\n$okTouches',
        FindingKind.changeShapePathMissing,
      );
      expect(found, isEmpty);
    });

    final invalid = <String, (String, String)>{
      'a non-string when entry is invalid for when': (
        '$head    when:\n      - 5\n$okTouches',
        'when',
      ),
      'a non-string path is invalid for path': (
        '$head$okWhen    touches:\n      - path: 5\n        do: edit\n',
        'path',
      ),
      'a non-string do is invalid for do': (
        '$head$okWhen    touches:\n      - path: app/lib/login.dart\n'
            '        do: 5\n',
        'do',
      ),
    };
    for (final MapEntry(key: name, value: (text, key)) in invalid.entries) {
      test(name, () async {
        final found = await _findings(text, FindingKind.changeShapeInvalid);
        expect(
          [for (final f in found) (f.keys['shape'], f.keys['key'])],
          [('s', key)],
        );
      });
    }

    test('a non-map file root is one invalid finding for the file', () async {
      final found = await _findings(
        '- app/lib\n',
        FindingKind.changeShapeInvalid,
      );
      expect(found, hasLength(1));
      expect(found.single.keys.containsKey('shape'), isFalse);
      expect(found.single.keys['key'], 'shapes');
    });
  });

  test('a doc-target check prints no change shape finding', () async {
    final project = await _project('''
shapes:
  - name: login
    when:
      - nope/dir
    touches:
      - path: nope/gone.dart
        do: add
  - name: bad
''');
    final report = await checkOf(project, docPath: loginStory);
    expect(
      spots(report, FindingKind.changeShapePathMissing) +
          spots(report, FindingKind.changeShapeInvalid),
      isEmpty,
    );
  });
}
