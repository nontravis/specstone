import 'dart:io';

import 'package:specstone_core/src/index_query/change_shapes.dart';
import 'package:test/test.dart';

import '../../helpers/temp_tree.dart';

void main() {
  test('an absent change shapes file reads no shape and no problem', () async {
    final root = await writeTree({});

    final read = ChangeShapes.read(root);

    expect(read.shapes, isEmpty);
    expect(read.problems, isEmpty);
  });

  test(
    'a well-formed file reads each shape, its when and touches lines',
    () async {
      final root = await writeTree({
        changeShapesPath: '''
shapes:
  - name: add a thing
    when:
      - packages/core/lib/<feature>/
      - packages/core/assets/
    touches:
      - path: packages/core/lib/index.dart
        do: export it
  - name: drop a thing
    when:
      - tool/
    touches:
      - path: tool/run.sh
        do: run it
      - path: README.md
        do: list it
''',
      });

      final read = ChangeShapes.read(root);

      expect(read.problems, isEmpty);
      expect(read.shapes.map((s) => s.name), ['add a thing', 'drop a thing']);
      final first = read.shapes.first;
      expect(first.when, [
        'packages/core/lib/<feature>/',
        'packages/core/assets/',
      ]);
      expect(first.whenLines, [4, 5]);
      expect(first.line, 2);
      expect(first.touches.single.path, 'packages/core/lib/index.dart');
      expect(first.touches.single.doing, 'export it');
      expect(first.touches.single.line, 7);
      expect(first.source, startsWith('  - name: add a thing\n'));
      expect(first.source, contains('        do: export it'));
      expect(first.source, isNot(contains('drop a thing')));
      final second = read.shapes.last;
      expect(second.touches.map((t) => t.path), ['tool/run.sh', 'README.md']);
      expect(second.touches.map((t) => t.line), [13, 15]);
      expect(second.source, startsWith('  - name: drop a thing\n'));
    },
  );

  test(
    'a shape lacking a key or holding an empty list is a problem naming it',
    () async {
      final root = await writeTree({
        changeShapesPath: '''
shapes:
  - name: no touches
    when:
      - lib/
  - when:
      - lib/
    touches:
      - path: lib/a.dart
        do: edit it
  - name: empty when
    when: []
    touches:
      - path: lib/a.dart
        do: edit it
  - name: no do
    when:
      - lib/
    touches:
      - path: lib/a.dart
  - name: fine
    when:
      - lib/
    touches:
      - path: lib/a.dart
        do: edit it
''',
      });

      final read = ChangeShapes.read(root);

      expect(read.problems.map((p) => (p.shape, p.key)), [
        ('no touches', 'touches'),
        ('shapes[1]', 'name'),
        ('empty when', 'when'),
        ('no do', 'do'),
      ]);
      expect(read.shapes.map((s) => s.name), ['fine']);
    },
  );

  test(
    'a file that is not YAML or holds no shapes list is one file problem',
    () async {
      for (final text in ['shapes: [', 'shapes:\n  name: x\n', '- name: x\n']) {
        final root = await writeTree({changeShapesPath: text});

        final read = ChangeShapes.read(root);

        expect(read.shapes, isEmpty, reason: text);
        expect(read.problems, hasLength(1), reason: text);
        expect(read.problems.single.shape, isNull, reason: text);
        expect(read.problems.single.key, 'shapes', reason: text);
      }
    },
  );

  test('a file that is not valid UTF-8 is one file problem', () async {
    final root = await writeTree({changeShapesPath: ''});
    await File('${root.path}/$changeShapesPath')
        .writeAsBytes([0x73, 0x3a, 0xff, 0xfe]);

    final read = ChangeShapes.read(root);

    expect(read.shapes, isEmpty);
    expect(read.problems.map((p) => (p.shape, p.key)), [(null, 'shapes')]);
  });

  test(
    'a scalar shape or a wrong-typed value is a problem with its line',
    () async {
      final root = await writeTree({
        changeShapesPath: '''
shapes:
  - foo
  - name: 1
    when: lib/
    touches:
      - x
  - name: ok
    when:
      - lib/
    touches:
      - path: lib/a.dart
        do: edit it
other: 1
''',
      });

      final read = ChangeShapes.read(root);

      expect(read.problems.map((p) => (p.shape, p.key, p.line)), [
        ('shapes[0]', 'name', 2),
        ('shapes[0]', 'when', 2),
        ('shapes[0]', 'touches', 2),
        ('shapes[1]', 'name', 3),
        ('shapes[1]', 'when', 4),
        ('shapes[1]', 'path', 6),
        ('shapes[1]', 'do', 6),
      ]);
      expect(read.shapes.map((s) => s.name), ['ok']);
      expect(read.shapes.single.source, endsWith('do: edit it\n'));
    },
  );

  test('a CRLF file keeps no carriage return in a shape source', () async {
    final root = await writeTree({
      changeShapesPath:
          'shapes:\r\n  - name: a\r\n    when:\r\n      - lib/\r\n'
          '    touches:\r\n      - path: lib/a.dart\r\n        do: x\r\n',
    });

    final read = ChangeShapes.read(root);

    expect(read.shapes.single.source, isNot(contains('\r')));
  });

  test(
    'a when prefix fits a path by whole segment, a placeholder any name',
    () async {
      final root = await writeTree({
        changeShapesPath: '''
shapes:
  - name: folder
    when:
      - lib/agent/
    touches:
      - path: lib/agent/x.md
        do: edit it
  - name: placeholder
    when:
      - lib/<f>/a.dart
    touches:
      - path: lib/one/a.dart
        do: edit it
''',
      });
      final shapes = ChangeShapes.read(root);

      String namesFor(String path) =>
          RegExp('change shape: (.*) <==')
              .allMatches(changeShapeBlocks(shapes, {path}))
              .map((m) => m.group(1))
              .join(',');

      expect(namesFor('lib/agent/x.md'), 'folder');
      expect(namesFor('lib/agent'), 'folder');
      expect(namesFor('lib/agents/x.md'), '');
      expect(namesFor('lib/one/a.dart'), 'placeholder');
      expect(namesFor('lib/one/b.dart'), '');
      expect(namesFor('lib/a.dart'), '');
    },
  );

  test('fitting shapes print once each, in file order, as written', () async {
    final root = await writeTree({
      changeShapesPath: '''
shapes:
  - name: second in name, first in file
    when:
      - lib/
      - lib/agent/
    touches:
      - path: lib/a.dart
        do: edit it
  - name: broken
    when:
      - lib/
  - name: other
    when:
      - tool/
    touches:
      - path: tool/a.sh
        do: run it
  - name: last
    when:
      - lib/agent
    touches:
      - path: lib/b.dart
        do: edit it
''',
    });
    final shapes = ChangeShapes.read(root);

    final blocks = changeShapeBlocks(shapes, {'lib/agent/x.md', 'lib/y.dart'});

    expect(
      blocks,
      '==> change shape: second in name, first in file <==\n'
      '${shapes.shapes.first.source}\n'
      '==> change shape: last <==\n'
      '${shapes.shapes.last.source}\n',
    );
    expect(changeShapeBlocks(shapes, {'docs/x.md'}), isEmpty);
    expect(changeShapeBlocks(shapes, const {}), isEmpty);
  });

  test(
    'a shape renders from its values, so flow style and aliases print whole',
    () async {
      final root = await writeTree({
        changeShapesPath: '''
shared: &shared
  - {path: tool/b.sh, do: run it}
# a note about b
shapes: [{name: a, when: [lib/], touches: [{path: lib/a.dart, do: "edit: it"}]}, {name: b, when: [tool/], touches: *shared}]
''',
      });

      final read = ChangeShapes.read(root);

      expect(read.problems, isEmpty);
      expect(read.shapes.map((s) => s.name), ['a', 'b']);
      expect(
        read.shapes.first.source,
        '  - name: a\n    when:\n      - lib/\n    touches:\n'
        '      - path: lib/a.dart\n        do: "edit: it"\n',
      );
      expect(
        read.shapes.last.source,
        '  - name: b\n    when:\n      - tool/\n    touches:\n'
        '      - path: tool/b.sh\n        do: run it\n',
      );
    },
  );

  test('a comment between items stays out of the shape above it', () async {
    final root = await writeTree({
      changeShapesPath: '''
shapes:
  - name: a
    when:
      - lib/
    touches:
      - path: lib/a.dart
        do: edit it
  # b is for tools; never use for lib
  - name: b
    when:
      - tool/
    touches:
      - path: tool/b.sh
        do: run it
''',
    });

    final read = ChangeShapes.read(root);

    expect(read.shapes.first.source, isNot(contains('never use')));
  });

  test('a bad name, an empty when, or an empty path is a problem', () async {
    final root = await writeTree({
      changeShapesPath: '''
shapes:
  - name: ""
    when: [lib/]
    touches: [{path: lib/a.dart, do: x}]
  - name: |
      two
      lines
    when: [lib/]
    touches: [{path: lib/a.dart, do: x}]
  - name: a <== b
    when: [lib/]
    touches: [{path: lib/a.dart, do: x}]
  - name: dot when
    when: ["."]
    touches: [{path: lib/a.dart, do: x}]
  - name: empty when
    when: [""]
    touches: [{path: lib/a.dart, do: x}]
  - name: empty path
    when: [lib/]
    touches: [{path: "", do: x}]
  - name: placeholder first
    when: [<f>/a.dart]
    touches: [{path: <f>/a.dart, do: x}]
''',
    });

    final read = ChangeShapes.read(root);

    expect(read.problems.map((p) => (p.shape, p.key)), [
      ('shapes[0]', 'name'),
      ('shapes[1]', 'name'),
      ('shapes[2]', 'name'),
      ('dot when', 'when'),
      ('empty when', 'when'),
      ('empty path', 'path'),
    ]);
    expect(read.shapes.map((s) => s.name), ['placeholder first']);
  });

  test('a second shape with the same name is a name problem', () async {
    final root = await writeTree({
      changeShapesPath: '''
shapes:
  - name: a
    when: [lib/]
    touches: [{path: lib/a.dart, do: x}]
  - name: a
    when: [tool/]
    touches: [{path: tool/a.sh, do: y}]
''',
    });

    final read = ChangeShapes.read(root);

    expect(read.problems.map((p) => (p.shape, p.key, p.line)), [
      ('a', 'name', 5),
    ]);
    expect(read.shapes.single.when, ['lib/']);
  });
}
