// The test titles and literals are plan values kept as written.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:specstone_core/src/index_query/bundle.dart';
import 'package:specstone_core/src/index_query/bundle_file.dart';
import 'package:specstone_core/src/index_query/bundle_render.dart';
import 'package:specstone_core/src/index_query/code_bundle.dart';
import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/models/bundle_entry.dart';
import 'package:specstone_core/src/index_query/models/bundle_text.dart';
import 'package:specstone_core/src/index_query/models/read_plan.dart';
import 'package:specstone_core/src/index_query/read_answer.dart'
    show ReadAnswer, stubLineOf, stubLoadedBy;
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:test/test.dart';

import '../../helpers/index_fixture.dart';
import '../../helpers/nested_fixture.dart';
import '../../helpers/pick_modes.dart';
import '../../helpers/skill_doc_fixture.dart';
import '../../helpers/software_design_system.dart';

const _feature = 'docs/prds/features/f01_login/FEATURE.md';
const _fr =
    'docs/prds/features/f01_login/us01_email_login/fr01_validate_credentials.md';

/// A feature whose Problem holds a fenced `## ` line, and an FR that cites a
/// section and an item of another feature's docs.
const _layoutDocs = <String, String>{
  _feature:
      '---\nvision:\n  - PV-01\n---\n\n# Login\n\n'
      '## Problem\nUsers sign in.\n\n```markdown\n## Not a section\n```\n\n'
      '## Out-of-scope\n- Social sign-in — not planned\n',
  _fr:
      '---\nverify_method: test\n---\n\n# Validate credentials\n\n## Statement\n'
      'The system shall check the email, as [components](../../../../specs/f02_signup/ARCHITECTURE.md#components) '
      'and [INV-14](../../../../specs/f02_signup/DOMAIN.md#invariants) say, as '
      '[signing up](../../f02_signup/us01_create_account/USER_STORY.md) does.\n',
  'docs/specs/f02_signup/DOMAIN.md':
      '# Sign-up domain\n\n## Invariants\n'
      '- **INV-13** An account has one email.\n'
      '- **INV-14** An account locks after five failures.\n',
};

IndexedDoc _doc(String name) => IndexedDoc(
  docPath: 'prds/$name.md',
  docTypeId: 'fr',
  name: name,
  frontmatter: const {},
  tokens: 1,
);

/// Returns an answer of [count] docs, each of [sections] sections, whose text
/// holds one line per entry line.
ContextAnswer _answerOf(
  int count, {
  int sections = 1,
  String key = 'statement',
}) {
  final entries = <BundleEntry>[
    for (var i = 0; i < count; i++)
      BundleEntry(
        doc: _doc('d$i'),
        name: 'fr:d$i',
        summary: false,
        kind: BundleEntryKind.doc,
        sectionKey: null,
        itemId: null,
        featurePattern: null,
        first: 2 * i + 1,
        last: 2 * i + 1,
        sections: [
          for (var s = 0; s < sections; s++)
            EntrySection(key: '$key$s', first: 2 * i + 1),
        ],
      ),
  ];
  return ContextAnswer(
    text: '${List.filled(2 * count, 'x').join('\n')}\n',
    json: const {},
    entries: entries,
    tokens: 7,
  );
}

BundleEntry _entryOf(
  String name,
  int first,
  int last, {
  BundleEntryKind kind = BundleEntryKind.doc,
  bool summary = false,
  String? sectionKey,
  String? itemId,
  List<EntrySection> sections = const [],
  bool moved = false,
  bool loaded = false,
}) => BundleEntry(
  doc: _doc(name),
  name: 'fr:$name',
  summary: summary,
  kind: kind,
  sectionKey: sectionKey,
  itemId: itemId,
  featurePattern: null,
  first: first,
  last: last,
  sections: sections,
  moved: moved,
  loaded: loaded,
);

/// Returns one file of [count] docs named `<prefix><n>`, each of one section
/// and one line, as [_answerOf] does; the docs at [moved] are marked moved.
BundleText _fileOf(
  int count, {
  String prefix = 'd',
  Set<int> moved = const {},
}) => BundleText(
  text: '${List.filled(2 * count, 'x').join('\n')}\n',
  tokens: 7,
  entries: [
    for (var i = 0; i < count; i++)
      _entryOf(
        '$prefix$i',
        2 * i + 1,
        2 * i + 1,
        sections: [EntrySection(key: 'statement', first: 2 * i + 1)],
        moved: moved.contains(i),
      ),
  ],
);

/// Returns a split answer whose read-first file holds [readFirst] docs and
/// whose refs file holds [refs] docs.
ContextAnswer _splitOf(
  int readFirst,
  int refs, {
  BundleMode? mode,
  BundleText? refsFile,
}) {
  final first = _fileOf(readFirst);
  return ContextAnswer(
    text: first.text,
    json: {'for': ?mode?.wire},
    entries: first.entries,
    tokens: first.tokens,
    refs: refsFile ?? _fileOf(refs, prefix: 'r'),
  );
}

/// Returns a refs file of [count] docs `r<n>`, each a naming line, one text
/// line, and one section, closed as a bundle text closes.
BundleText _closedRefsOf(int count, {Set<int> moved = const {}}) {
  final blocks = [
    for (var i = 0; i < count; i++)
      '==> fr:r$i · prds/r$i.md <==\n## Statement\nx',
  ];
  final starts = [for (var i = 0; i < count; i++) 4 * i + 1];
  return BundleText(
    text:
        '${blocks.join('\n\n')}\n==> bundle: $count docs, 9 tokens <==\n'
        '${[for (var i = 0; i < count; i++) '- fr:r$i\n'].join()}',
    tokens: 9,
    entries: [
      for (var i = 0; i < count; i++)
        _entryOf(
          'r$i',
          starts[i],
          starts[i] + 2,
          sections: [EntrySection(key: 'statement', first: starts[i] + 1)],
          moved: moved.contains(i),
        ),
    ],
  );
}

/// Returns a line of [tokens] est. tokens, four characters each.
String _lineOf(int tokens) => 'x' * (4 * tokens);

/// Returns one block of a read-first file: its naming line, then [body].
List<String> _blockOf(int index, List<String> body) => [
  '==> fr:p$index · prds/p$index.md <==',
  ...body,
];

/// Returns a read-first file of [blocks] joined by a blank line, after the
/// [head] lines, closed by a closing line and a list, with one entry per block.
BundleText _planFileOf(
  List<List<String>> blocks, {
  List<String> head = const [],
}) {
  final lines = [...head];
  final entries = <BundleEntry>[];
  for (final (i, block) in blocks.indexed) {
    if (i > 0) lines.add('');
    final first = lines.length + 1;
    lines.addAll(block);
    entries.add(_entryOf('p$i', first, lines.length));
  }
  lines
    ..add('==> bundle: ${blocks.length} docs, 1 tokens <==')
    ..add('- fr:p0');
  final text = '${lines.join('\n')}\n';
  return BundleText(text: text, entries: entries, tokens: tokenSizeOf(text));
}

/// The refs file's lines, the stdout reply, and the answer of a written
/// bundle.
final class _WrittenRefs {
  const new({required this.lines, required this.reply, required this.answer});

  final List<String> lines;
  final ReadAnswer reply;
  final ContextAnswer answer;
}

int _lineCountOfText(BundleText file) =>
    const LineSplitter().convert(file.text).length;

List<List<int>> _pairsOf(ReadPlan plan) => [
  for (final range in plan.ranges) [range.first, range.last],
];

void main() {
  group('readPlanOf, the read ranges of a read-first file', () {
    test('a file within the limit is one range of every line', () {
      final file = _planFileOf([
        _blockOf(0, [_lineOf(100)]),
        _blockOf(1, [_lineOf(100)]),
        _blockOf(2, [_lineOf(100)]),
      ]);
      final plan = readPlanOf(file);
      expect(_pairsOf(plan), [
        [1, _lineCountOfText(file)],
      ]);
      expect(plan.overLimitLines, isEmpty);
    });

    test('a read range closes at 20000 est. tokens', () {
      const cases = [
        (blocks: 6, lineTokens: readRangeTokenLimit ~/ 4 - 25, split: 4),
        (blocks: 8, lineTokens: 3900, split: 5),
      ];
      for (final c in cases) {
        final file = _planFileOf([
          for (var i = 0; i < c.blocks; i++)
            _blockOf(i, [_lineOf(c.lineTokens)]),
        ]);
        final start = file.entries[c.split].first;
        expect(_pairsOf(readPlanOf(file)), [
          [1, start - 1],
          [start, _lineCountOfText(file)],
        ], reason: '${c.blocks} blocks of ${c.lineTokens} tokens');
      }
    });

    test('a part over the limit cuts before its last fitting heading outside fenced code', () {
      final file = _planFileOf([
        _blockOf(0, [
          '## A',
          _lineOf(readRangeTokenLimit ~/ 2 - 500),
          '## B',
          _lineOf(readRangeTokenLimit ~/ 2 - 500),
          '## C',
          _lineOf(readRangeTokenLimit ~/ 40),
          '```markdown',
          '## Fake',
          '```',
          _lineOf(readRangeTokenLimit ~/ 2),
        ]),
        _blockOf(1, ['small']),
      ]);
      final lines = file.text.split('\n');
      final heading = lines.indexOf('## C') + 1;
      expect(lines.indexOf('## Fake') + 1, greaterThan(heading));
      expect(_pairsOf(readPlanOf(file)), [
        [1, heading - 1],
        [heading, _lineCountOfText(file)],
      ]);
    });

    test(
      'an oversized part with no fitting heading cuts at its last fitting line',
      () {
        final file = _planFileOf([
          _blockOf(0, [
            for (var i = 0; i < 6; i++) _lineOf(readRangeTokenLimit ~/ 4 - 100),
          ]),
          _blockOf(1, ['small']),
        ]);
        expect(_pairsOf(readPlanOf(file)), [
          [1, 5],
          [6, _lineCountOfText(file)],
        ]);
      },
    );

    test('a lone oversized line gets a range of its own and is listed', () {
      final file = _planFileOf([
        _blockOf(0, ['a', _lineOf(125000), 'b']),
        _blockOf(1, ['small']),
      ]);
      final plan = readPlanOf(file);
      expect(_pairsOf(plan), [
        [1, 2],
        [3, 3],
        [4, _lineCountOfText(file)],
      ]);
      expect(plan.overLimitLines, [3]);
    });

    test('a code target line on line 1 starts the first range', () {
      final file = _planFileOf(
        [
          for (var i = 0; i < 6; i++)
            _blockOf(i, [_lineOf(readRangeTokenLimit ~/ 4 - 25)]),
        ],
        head: ['==> code target: jaspr <=='],
      );
      final pairs = _pairsOf(readPlanOf(file));
      expect(file.entries.first.first, 2);
      expect(pairs.first.first, 1);
      expect(pairs, hasLength(2));
      expect(pairs.first.last, file.entries[4].first - 1);
      expect(pairs.last.last, _lineCountOfText(file));
    });
  });

  group('refsPathOf, the refs file of a path', () {
    test('a named path takes .refs before its extension, or at its end when it has none', () {
      expect(refsPathOf('a.implement.jaspr.txt'), 'a.implement.jaspr.refs.txt');
      expect(refsPathOf('out/b.txt'), 'out/b.refs.txt');
      expect(refsPathOf('out/b'), 'out/b.refs');
    });
    test(
      'a dotted folder or a dot file has no extension to put .refs before',
      () {
        expect(refsPathOf('out.d/b'), 'out.d/b.refs');
        expect(refsPathOf('out/.bundle'), 'out/.bundle.refs');
      },
    );
  });

  group('bundleFileName, the Name rule', () {
    test('a target and its mode', () {
      expect(
        bundleFileName(
          targets: ['index_query/get_task_bundle'],
          mode: BundleMode.design,
          summary: false,
          noProject: false,
        ),
        'index_query-get_task_bundle.design.txt',
      );
    });
    test('a --code path takes code- and each separator written -', () {
      expect(
        bundleFileName(
          codePath: 'app/lib/login.dart',
          mode: BundleMode.implement,
          summary: false,
          noProject: false,
        ),
        'code-app-lib-login.dart.implement.txt',
      );
      expect(
        bundleFileName(
          codePath: r'app\lib\login.dart',
          mode: BundleMode.query,
          summary: false,
          noProject: false,
        ),
        'code-app-lib-login.dart.query.txt',
      );
    });
    test('--target adds its name before .txt', () {
      expect(
        bundleFileName(
          targets: ['feedback/toast/show_toast'],
          mode: BundleMode.implement,
          summary: false,
          noProject: false,
          codeTarget: 'jaspr',
        ),
        'feedback-toast-show_toast.implement.jaspr.txt',
      );
    });
    test('--groups sets .g<k> right before .txt, after the --target part', () {
      expect(
        bundleFileName(
          targets: ['shop/cart'],
          mode: BundleMode.design,
          summary: false,
          noProject: false,
          group: 2,
        ),
        'shop-cart.design.g2.txt',
      );
      expect(
        bundleFileName(
          targets: ['feedback/toast/show_toast'],
          mode: BundleMode.implement,
          summary: false,
          noProject: true,
          codeTarget: 'jaspr',
          group: 2,
        ),
        'feedback-toast-show_toast.implement-no-project.jaspr.g2.txt',
      );
    });
    test('--summary and --no-project follow the mode', () {
      expect(
        bundleFileName(
          targets: ['login'],
          mode: BundleMode.design,
          summary: true,
          noProject: true,
        ),
        'login.design-summary-no-project.txt',
      );
      expect(
        bundleFileName(
          targets: ['login'],
          mode: BundleMode.implement,
          summary: false,
          noProject: true,
        ),
        'login.implement-no-project.txt',
      );
    });
    test('a <doc type>:<name> target writes its : as -', () {
      expect(
        bundleFileName(
          targets: ['architecture:login'],
          mode: BundleMode.implement,
          summary: false,
          noProject: false,
        ),
        'architecture-login.implement.txt',
      );
    });

    String longName(String codePath, BundleMode mode, {String? codeTarget}) =>
        bundleFileName(
          codePath: codePath,
          mode: mode,
          summary: false,
          noProject: false,
          codeTarget: codeTarget,
        );

    int bytesOf(String text) => utf8.encode(text).length;

    test('a 300-byte name keeps its head and ends in a hash', () {
      final path = 'a' * 295;
      final name = longName(path, BundleMode.implement);
      final uncut = 'code-$path.implement.txt';
      expect(bytesOf(name), lessThanOrEqualTo(250));
      expect(name, matches(RegExp(r'^code-a+-[0-9a-f]{8}\.implement\.txt$')));
      expect(
        name,
        contains(
          '-${sha256.convert(utf8.encode(uncut)).toString().substring(0, 8)}.',
        ),
      );
    });

    test('an implement name whose refs name would pass 255 bytes is cut', () {
      final name = longName('a' * 234, BundleMode.implement);
      expect(bytesOf('code-${'a' * 234}.implement.txt'), 253);
      expect(bytesOf(name), lessThanOrEqualTo(250));
      expect(name, endsWith('.implement.txt'));
    });

    test('a query name of 253 bytes keeps its name', () {
      final path = 'a' * 238;
      final uncut = 'code-$path.query.txt';
      expect(bytesOf(uncut), 253);
      expect(longName(path, BundleMode.query), uncut);
    });

    test('a name of 250 bytes keeps its name in every mode', () {
      for (final mode in pickModes) {
        final path = 'a' * (250 - 'code-'.length - '.${mode.wire}.txt'.length);
        final uncut = 'code-$path.${mode.wire}.txt';
        expect(bytesOf(uncut), 250);
        expect(longName(path, mode), uncut, reason: mode.wire);
      }
    });

    test('a --target part stays after the hash', () {
      final name = longName(
        'a' * 295,
        BundleMode.implement,
        codeTarget: 'jaspr',
      );
      expect(name, endsWith('.implement.jaspr.txt'));
      expect(bytesOf(name), lessThanOrEqualTo(250));
    });

    test('a multibyte target is cut on a code point boundary', () {
      for (final character in ['\u65e5', '\u{1F600}']) {
        final name = bundleFileName(
          targets: [character * 100],
          mode: BundleMode.implement,
          summary: false,
          noProject: false,
        );
        expect(utf8.decode(utf8.encode(name)), name);
        expect(bytesOf(name), lessThanOrEqualTo(250));
        expect(name, endsWith('.implement.txt'));
      }
    });

    test('two targets join with a plus in the order given', () {
      String nameOf(List<String> targets, {String? codeTarget}) =>
          bundleFileName(
            targets: targets,
            mode: BundleMode.design,
            summary: false,
            noProject: false,
            codeTarget: codeTarget,
          );
      const trim = 'index_query/task_bundle/trim_task_bundle';
      const get = 'index_query/task_bundle/get_task_bundle';
      expect(
        nameOf([get, trim]),
        'index_query-task_bundle-get_task_bundle+'
        'index_query-task_bundle-trim_task_bundle.design.txt',
      );
      expect(
        nameOf([trim, get]),
        'index_query-task_bundle-trim_task_bundle+'
        'index_query-task_bundle-get_task_bundle.design.txt',
      );
      expect(
        nameOf(['login', 'architecture:login'], codeTarget: 'jaspr'),
        'login+architecture-login.design.jaspr.txt',
      );
    });

    test('a joined name past 255 bytes is cut as one name', () {
      final first = 'a' * 150;
      final second = 'b' * 150;
      final name = bundleFileName(
        targets: [first, second],
        mode: BundleMode.implement,
        summary: false,
        noProject: false,
      );
      final uncut = '$first+$second.implement.txt';
      final hash = sha256
          .convert(utf8.encode(uncut))
          .toString()
          .substring(0, 8);
      expect(bytesOf(name), lessThanOrEqualTo(250));
      expect(
        name,
        matches(RegExp(r'^a{150}\+b+-[0-9a-f]{8}\.implement\.txt$')),
      );
      expect(name, endsWith('-$hash.implement.txt'));
    });
  });

  group('bundleIndex', () {
    test('the header, then each doc and part as <name> (<doc type>) · <first>-<last>, marks after the range', () {
      final answer = ContextAnswer(
        text: 'a\nb\nc\n\nd\ne\n\nf\n\ng\n\nh\n\ni\n',
        json: const {},
        entries: [
          BundleEntry(
            doc: _doc('one'),
            name: 'fr:one',
            summary: false,
            kind: BundleEntryKind.doc,
            sectionKey: null,
            itemId: null,
            featurePattern: null,
            first: 1,
            last: 3,
            sections: const [
              EntrySection(key: 'statement', first: 2),
              EntrySection(key: 'edge_cases', first: 3),
            ],
          ),
          BundleEntry(
            doc: _doc('two'),
            name: 'fr:two',
            summary: false,
            kind: BundleEntryKind.cited,
            sectionKey: 'statement',
            itemId: null,
            featurePattern: null,
            first: 5,
            last: 6,
            sections: const [EntrySection(key: 'statement', first: 5)],
          ),
          BundleEntry(
            doc: _doc('three'),
            name: 'fr:three',
            summary: false,
            kind: BundleEntryKind.cited,
            sectionKey: 'edge_cases',
            itemId: 'E01',
            featurePattern: null,
            first: 8,
            last: 8,
            sections: const [],
          ),
          BundleEntry(
            doc: _doc('four'),
            name: 'fr:four',
            summary: true,
            kind: BundleEntryKind.doc,
            sectionKey: null,
            itemId: null,
            featurePattern: null,
            first: 10,
            last: 10,
            sections: const [EntrySection(key: 'use_case', first: 10)],
          ),
          BundleEntry(
            doc: _doc('five'),
            name: 'fr:five',
            summary: true,
            kind: BundleEntryKind.cited,
            sectionKey: null,
            itemId: null,
            featurePattern: null,
            first: 12,
            last: 12,
            sections: const [],
          ),
          const BundleEntry(
            name: 'prds/notes.txt',
            doc: IndexedDoc(
              docPath: 'prds/notes.txt',
              name: 'prds/notes.txt',
              frontmatter: {},
              tokens: 0,
            ),
            summary: false,
            kind: BundleEntryKind.cited,
            sectionKey: null,
            itemId: null,
            featurePattern: null,
            first: 14,
            last: 14,
            sections: [],
          ),
        ],
        tokens: 42,
      );
      expect(
        bundleIndex(answer, '/work/shop/.specstone/bundles/x.design.txt'),
        '==> bundle: 2 docs, 42 tokens, 14 lines · /work/shop/.specstone/bundles/x.design.txt <==\n'
        '- fr:one · 1-3 · statement 2, edge_cases 3\n'
        '- fr:two · 5-6 · cited statement · statement 5\n'
        '- fr:three · 8-8 · cited edge_cases [E01]\n'
        '- fr:four · 10-10 · summary · use_case 10\n'
        '- fr:five · 12-12 · summary · cited\n'
        '- prds/notes.txt · 14-14 · cited\n',
      );
    });
    test('a code target prints its line before the header, and --json holds codeTarget', () {
      final base = _answerOf(1);
      final answer = ContextAnswer(
        text: base.text,
        json: base.json,
        entries: base.entries,
        tokens: base.tokens,
        codeTarget: 'jaspr',
      );
      final index = bundleIndex(answer, '/p');
      expect(index, startsWith('==> code target: jaspr <==\n==> bundle: '));
      expect(bundleIndexJson(answer, '/p')['codeTarget'], 'jaspr');
      expect(bundleIndex(base, '/p'), startsWith('==> bundle: '));
      expect(bundleIndexJson(base, '/p').containsKey('codeTarget'), isFalse);
    });

    ContextAnswer withTarget(ContextAnswer base) => ContextAnswer(
      text: base.text,
      json: base.json,
      entries: base.entries,
      tokens: base.tokens,
      codeTarget: 'jaspr',
    );

    test('a code target line, the header, and 198 entries make 200 lines and keep their sections', () {
      final index = bundleIndex(withTarget(_answerOf(198)), '/p');
      expect(const LineSplitter().convert(index), hasLength(200));
      expect(index, contains('- fr:d197 · 395-395 · statement0 395\n'));
    });
    test('a code target line, the header, and 199 entries pass 200 lines and drop the sections', () {
      final index = bundleIndex(withTarget(_answerOf(199)), '/p');
      expect(const LineSplitter().convert(index), hasLength(201));
      expect(index, contains('- fr:d198 · 397-397\n'));
      expect(index, isNot(contains('statement0')));
    });

    test('an index of 200 lines keeps its sections', () {
      final index = bundleIndex(_answerOf(199), '/p');
      expect(const LineSplitter().convert(index), hasLength(200));
      expect(index, contains('- fr:d198 · 397-397 · statement0 397\n'));
    });
    test('an index past 200 lines lists every doc and no section', () {
      final index = bundleIndex(_answerOf(200), '/p');
      final lines = const LineSplitter().convert(index);
      expect(lines, hasLength(201));
      expect(lines[1], '- fr:d0 · 1-1');
      expect(lines.last, '- fr:d199 · 399-399');
      expect(index, isNot(contains('statement')));
    });
    test('an index past 8 KiB lists every doc and no section', () {
      final answer = _answerOf(10, sections: 40, key: 'a_long_section_key_');
      final sectionsText = [
        for (final entry in answer.entries)
          for (final s in entry.sections) '${s.key} ${s.first}, ',
      ].join();
      expect(utf8.encode(sectionsText).length, greaterThan(8192));
      final index = bundleIndex(answer, '/p');
      expect(const LineSplitter().convert(index), hasLength(11));
      expect(index, isNot(contains('a_long_section_key_')));
      expect(index, endsWith('- fr:d9 · 19-19\n'));
    });
    test('an index of exactly 8,192 bytes keeps its sections', () {
      const shown = '/p';
      const header = '==> bundle: 1 docs, 7 tokens, 2 lines · $shown <==\n';
      const fixed = '- fr:d0 · 1-1 · ';
      final room = 8192 - utf8.encode('$header$fixed').length - ' 1\n'.length;
      final answer = _answerOf(1, key: 'k' * (room - 1));
      final index = bundleIndex(answer, shown);
      expect(utf8.encode(index).length, 8192);
      expect(index, contains('k' * (room - 1)));
      final over = bundleIndex(_answerOf(1, key: 'k' * room), shown);
      expect(over, isNot(contains('k' * room)));
    });
    test('--json holds out, tokens, lines, and each doc with its sections, past the bound too', () {
      final json = bundleIndexJson(_answerOf(200), '/p/b.txt');
      expect(json.keys.toList(), ['out', 'tokens', 'lines', 'docs']);
      expect(json['out'], '/p/b.txt');
      expect(json['tokens'], 7);
      expect(json['lines'], 400);
      final docs = json['docs']! as List<Object>;
      expect(docs, hasLength(200));
      expect(docs.first, {
        'name': 'd0',
        'docType': 'fr',
        'path': 'prds/d0.md',
        'lines': [1, 1],
        'summary': false,
        'cited': false,
        'sections': [
          {'key': 'statement0', 'first': 1},
        ],
      });
    });

    test("the plan prints second, under the first file's header, in implement and design", () {
      for (final mode in [BundleMode.implement, BundleMode.design]) {
        final index = bundleIndex(
          _splitOf(2, 2, mode: mode),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        final lines = const LineSplitter().convert(index);
        expect(lines[0], startsWith('==> bundle: 2 docs, 7 tokens, 4 lines'));
        expect(lines[1], 'read whole, in 1 read: lines 1-4');
        expect('read whole'.allMatches(index), hasLength(3));
      }
      final refsHeader = bundleIndex(
        _splitOf(2, 2, mode: BundleMode.design),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      ).split('\n').indexWhere((line) => line.contains('b.refs.txt'));
      expect(refsHeader, greaterThan(2));
      final query = ContextAnswer(
        text: 'x\n',
        json: {'for': BundleMode.query.wire},
        entries: [_entryOf('d0', 1, 1)],
        tokens: 1,
      );
      expect(bundleIndex(query, '/p/b.txt'), isNot(contains('read whole')));
    });
    test('an index past the line bound lists docs only and keeps the read plan line', () {
      final kept = bundleIndex(
        _splitOf(195, 1, mode: BundleMode.implement),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(const LineSplitter().convert(kept), hasLength(201));
      expect(kept, contains('- fr:d194 · 389-389 · statement 389\n'));
      final dropped = bundleIndex(
        _splitOf(196, 1, mode: BundleMode.implement),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      final lines = const LineSplitter().convert(dropped);
      expect(lines[1], 'read whole, in 1 read: lines 1-392');
      expect(dropped, isNot(contains('statement')));
      expect(lines, contains('- fr:d195 · 391-391'));
    });
    // D3
    test('the last two index lines repeat the read-first header and the read plan line in implement, design, and review', () {
      for (final mode in [
        BundleMode.implement,
        BundleMode.design,
        BundleMode.review,
      ]) {
        final lines = const LineSplitter().convert(
          bundleIndex(
            _splitOf(2, 2, mode: mode),
            '/p/b.txt',
            refsPath: '/p/b.refs.txt',
          ),
        );
        expect(lines[0], startsWith('==> bundle: 2 docs, 7 tokens, 4 lines'));
        expect(lines[lines.length - 2], lines[0], reason: mode.wire);
        expect(lines.last, lines[1], reason: mode.wire);
        expect(lines[1], startsWith('read whole'), reason: mode.wire);
      }
    });
    // D3
    test('an index at the 200-line cap before the repeated pair drops its sections and still ends with that pair', () {
      final answer = _splitOf(198, 1, mode: BundleMode.implement);
      final counted = countedBundleIndex(
        answer,
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(const LineSplitter().convert(counted), hasLength(203));
      expect(fitsIndexBound(counted), isFalse);
      final lines = const LineSplitter().convert(
        bundleIndex(answer, '/p/b.txt', refsPath: '/p/b.refs.txt'),
      );
      expect(lines, contains('- fr:d197 · 395-395'));
      expect(lines.join('\n'), isNot(contains('statement')));
      expect(lines[lines.length - 2], lines[0]);
      expect(lines.last, 'read whole, in 1 read: lines 1-396');
    });
    // D3
    test('a query index repeats no header or plan line at its end', () {
      final query = ContextAnswer(
        text: 'x\n',
        json: {'for': BundleMode.query.wire},
        entries: [_entryOf('d0', 1, 1)],
        tokens: 1,
      );
      final lines = const LineSplitter().convert(
        bundleIndex(query, '/p/b.txt'),
      );
      expect(lines, hasLength(2));
      expect(lines.last, '- fr:d0 · 1-1');
    });
  });

  group('bundleIndex and its --json hold each feature pattern part', () {
    BundleEntry docEntry(String name, int first, int last) => BundleEntry(
      doc: _doc(name),
      name: 'fr:$name',
      summary: false,
      kind: BundleEntryKind.doc,
      sectionKey: null,
      itemId: null,
      featurePattern: null,
      first: first,
      last: last,
      sections: [EntrySection(key: 'statement', first: first)],
    );
    BundleEntry partEntry(String id, int first, int last) => BundleEntry(
      name: 'feature:login',
      doc: const IndexedDoc(
        docPath: 'prds/features/f01_login/FEATURE.md',
        docTypeId: 'feature',
        name: 'login',
        frontmatter: {},
        tokens: 1,
      ),
      summary: false,
      kind: BundleEntryKind.pattern,
      sectionKey: null,
      itemId: null,
      featurePattern: id,
      first: first,
      last: last,
      sections: const [],
    );
    ContextAnswer answerOf(String mode) => ContextAnswer(
      text: 'a\nb\n\nc\nd\n\ne\nf\n',
      json: {'for': mode},
      entries: [
        docEntry('login', 1, 2),
        partEntry('auth', 4, 5),
        docEntry('story', 7, 8),
      ],
      tokens: 9,
    );

    test('a part gets `- <id> (feature pattern) · <first>-<last>` with no section, where it prints', () {
      expect(
        bundleIndex(answerOf('design'), '/p/b.txt'),
        '==> bundle: 2 docs, 9 tokens, 8 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-8\n'
        '- fr:login · 1-2 · statement 1\n'
        '- auth (feature pattern) · 4-5\n'
        '- fr:story · 7-8 · statement 7\n'
        '==> bundle: 2 docs, 9 tokens, 8 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-8\n',
      );
    });
    test(
      'a part stays one line without sections when the index drops them',
      () {
        final base = answerOf('design');
        final padding = _answerOf(200);
        final answer = ContextAnswer(
          text: base.text,
          json: base.json,
          entries: [...base.entries, ...padding.entries],
          tokens: base.tokens,
        );
        final index = bundleIndex(answer, '/p');
        expect(index, contains('- auth (feature pattern) · 4-5\n'));
        expect(index, isNot(contains('statement')));
      },
    );
    test('in a design reply --json lists docs without parts, then featurePatterns as {id, doc, lines}', () {
      final json = bundleIndexJson(answerOf('design'), '/p/b.txt');
      expect(json.keys.toList(), [
        'out',
        'tokens',
        'lines',
        'docs',
        'reads',
        'featurePatterns',
      ]);
      expect(
        [for (final doc in json['docs']! as List) (doc as Map)['name']],
        ['login', 'story'],
      );
      expect(json['featurePatterns'], [
        {
          'id': 'auth',
          'doc': 'feature:login',
          'lines': [4, 5],
        },
      ]);
    });
    test('a design reply where no part joins gives featurePatterns: []', () {
      final base = _answerOf(1);
      final answer = ContextAnswer(
        text: base.text,
        json: const {'for': 'design'},
        entries: base.entries,
        tokens: base.tokens,
      );
      expect(bundleIndexJson(answer, '/p')['featurePatterns'], isEmpty);
    });
    test('outside design --json has no featurePatterns key', () {
      for (final mode in ['implement', 'query']) {
        final json = bundleIndexJson(answerOf(mode), '/p/b.txt');
        expect(json, isNot(contains('featurePatterns')));
      }
    });
  });

  group('bundleIndex and its --json of a split answer', () {
    ContextAnswer splitAnswer({String? codeTarget}) => ContextAnswer(
      text: 'a\nb\n\nc\n',
      json: const {},
      tokens: 5,
      codeTarget: codeTarget,
      entries: [
        _entryOf(
          'one',
          1,
          2,
          sections: [const EntrySection(key: 'statement', first: 2)],
        ),
        _entryOf('one', 4, 4, kind: BundleEntryKind.names),
      ],
      refs: BundleText(
        text: 'x\n\ny\nz\n',
        tokens: 3,
        entries: [
          _entryOf('two', 1, 1, summary: true),
          _entryOf(
            'three',
            3,
            3,
            kind: BundleEntryKind.cited,
            sectionKey: 'statement',
            itemId: 'E01',
            sections: [const EntrySection(key: 'statement', first: 3)],
          ),
          _entryOf(
            'one',
            4,
            4,
            kind: BundleEntryKind.citedBy,
            sectionKey: 'invariants',
            itemId: 'INV-14',
          ),
        ],
      ),
    );

    test('the index prints the read-first header and lines, then the refs header and lines, each counting its own file', () {
      expect(
        bundleIndex(splitAnswer(), '/p/b.txt', refsPath: '/p/b.refs.txt'),
        '==> bundle: 1 docs, 5 tokens, 4 lines · /p/b.txt <==\n'
        '- fr:one · 1-2 · statement 2\n'
        '- fr:one · 4-4 · names\n'
        '==> bundle: 1 docs, 3 tokens, 4 lines · /p/b.refs.txt <==\n'
        '- fr:two · 1-1 · summary\n'
        '- fr:three · 3-3 · cited statement [E01] · statement 3\n'
        '- fr:one · 4-4 · cited by [INV-14]\n',
      );
    });
    test('a code target line comes first, before both headers', () {
      final index = bundleIndex(
        splitAnswer(codeTarget: 'jaspr'),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(
        index,
        startsWith('==> code target: jaspr <==\n==> bundle: 1 docs, 5'),
      );
      expect(index.split('==> code target').length, 2);
    });
    test('the index bound counts both files together: 200 lines keep every section', () {
      final index = bundleIndex(
        _splitOf(99, 99),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(const LineSplitter().convert(index), hasLength(200));
      expect(index, contains('- fr:d98 · 197-197 · statement 197\n'));
      expect(index, contains('- fr:r98 · 197-197 · statement 197\n'));
    });
    test('the index bound counts both files together: 201 lines drop the sections of both and keep every doc', () {
      final index = bundleIndex(
        _splitOf(100, 99),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      final lines = const LineSplitter().convert(index);
      expect(lines, hasLength(201));
      expect(index, isNot(contains('statement')));
      expect(lines, contains('- fr:d99 · 199-199'));
      expect(lines.last, '- fr:r98 · 197-197');
    });

    test('--json adds a refs object of {out, tokens, lines, docs}, and docs hold docs and appended parts only', () {
      final json = bundleIndexJson(
        splitAnswer(),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(json.keys.toList(), ['out', 'tokens', 'lines', 'docs', 'refs']);
      expect(
        [for (final doc in json['docs']! as List) (doc as Map)['name']],
        ['one'],
      );
      final refs = json['refs']! as Map<String, Object?>;
      expect(refs.keys.toList(), ['out', 'tokens', 'lines', 'docs']);
      expect(refs['out'], '/p/b.refs.txt');
      expect(refs['tokens'], 3);
      expect(refs['lines'], 4);
      final docs = (refs['docs']! as List).cast<Map<String, Object?>>();
      expect([for (final doc in docs) doc['name']], ['two', 'three']);
      expect([for (final doc in docs) doc['cited']], [false, true]);
      expect(docs.first['summary'], isTrue);
    });
    test('the read-first and refs objects each carry reads, one pair per range of their own file', () {
      final answer = _splitOf(2, 3, mode: BundleMode.design);
      final json = bundleIndexJson(
        answer,
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(json['reads'], [
        [1, 4],
      ]);
      expect(
        (json['refs']! as Map<String, Object>)['reads'],
        _pairsOf(readPlanOf(answer.refs!)),
      );
      expect((json['refs']! as Map<String, Object>)['reads'], [
        [1, 6],
      ]);
    });
    test('an unsplit answer has no refs object and prints one header', () {
      final json = bundleIndexJson(_answerOf(1), '/p/b.txt');
      expect(json, isNot(contains('refs')));
      expect(
        '==> bundle: '.allMatches(bundleIndex(_answerOf(1), '/p/b.txt')),
        hasLength(1),
      );
    });
  });

  group('answerContext places each doc and part', () {
    void expectPlaced(ContextAnswer answer) {
      final lines = answer.text.split('\n');
      expect(answer.entries, isNotEmpty);
      for (final entry in answer.entries) {
        final reason = '${entry.doc.name} at ${entry.first}';
        expect(lines[entry.first - 1], startsWith('==> '), reason: reason);
        expect(lines[entry.last - 1], isNotEmpty, reason: reason);
        expect(
          lines[entry.last],
          anyOf('', startsWith('==> bundle: ')),
          reason: reason,
        );
        for (final section in entry.sections) {
          expect(
            lines[section.first - 1],
            startsWith('## '),
            reason: '$reason ${section.key}',
          );
          expect(section.first, inInclusiveRange(entry.first, entry.last));
        }
      }
    }

    /// Returns the one index line of [answer] that matches [pattern].
    void expectIndexLine(ContextAnswer answer, String pattern) {
      final lines = bundleIndex(answer, '/p').split('\n');
      expect(lines.where(RegExp('^$pattern\$').hasMatch), hasLength(1));
    }

    test('implement: picked docs and cited parts, a fenced ## line no section', () async {
      final index = await indexWith(_layoutDocs);
      final answer = answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.implement,
          noProject: false,
        ),
        targets: ['login/email_login'],
      );
      expectPlaced(answer);
      final feature = answer.entries.singleWhere(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'feature',
      );
      expect(
        [for (final s in feature.sections) s.key],
        ['problem', 'out_of_scope'],
      );
      expectIndexLine(
        answer,
        r'- feature:login · \d+-\d+ · problem \d+, out_of_scope \d+',
      );
      expectIndexLine(
        answer,
        r'- architecture:signup · \d+-\d+ · cited components · components \d+',
      );
      expectIndexLine(
        answer,
        r'- rulebook:signup · \d+-\d+ · cited invariants \[INV-14\]',
      );
      expectIndexLine(
        answer,
        r'- user_story:signup/create_account · \d+-\d+ · summary · cited · use_case \d+',
      );
      expect(
        answer.entries.where((e) => e.kind != BundleEntryKind.cited),
        hasLength(11),
      );
    });
    test('the suffix moves no index range, read plan, or section line', () async {
      final index = await indexWith(_layoutDocs);
      final answer = answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.implement,
          noProject: false,
        ),
        targets: ['login/email_login'],
      );
      final lines = answer.text.split('\n');
      final feature = answer.entries.singleWhere(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'feature',
      );

      expectPlaced(answer);
      for (final section in feature.sections) {
        expect(lines[section.first - 1], endsWith(' {#${section.key}}'));
      }
      final problem = feature.sections.first;
      expect(lines[problem.first - 1], '## Problem {#problem}');
      expect(lines[problem.first], 'Users sign in.');
      expectIndexLine(
        answer,
        '- feature:login · \\d+-\\d+ · problem ${problem.first}, out_of_scope \\d+',
      );
    });
    test(
      'design --summary: summary docs place their summary sections',
      () async {
        final index = await indexWith();
        final answer = answerContext(
          index,
          pickBundle(
            index,
            ['login'],
            BundleMode.design,
            noProject: false,
            summary: true,
          ),
          targets: ['login'],
        );
        expectPlaced(answer);
        expectIndexLine(
          answer,
          r'- user_story:login/email_login · \d+-\d+ · summary · use_case \d+',
        );
      },
    );
    test('a naming-line part has one index line with its range and cited, no section', () async {
      final index = await indexWith({
        'docs/prds/PROJECT.md':
            '---\nowner: Owner\n---\n\n# Project context\n\n## Project name\n'
            'Login demo; see [resets](../measurements/fewer_resets/MEASUREMENT.md).\n',
        'docs/measurements/fewer_resets/MEASUREMENT.md':
            '# Fewer resets\n\n## Scope\n- Resets per week.\n',
      });
      final answer = answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.implement,
          noProject: false,
        ),
        targets: ['login/email_login'],
      );
      expectPlaced(answer);
      expectIndexLine(answer, r'- measurement:fewer_resets · (\d+)-\1 · cited');
      final entry = bundleIndexJson(answer, '/p')['docs']! as List;
      expect(
        entry.firstWhere((d) => (d as Map)['name'] == 'fewer_resets'),
        containsPair('sections', isEmpty),
      );
    });
    test('an appended cut has one index line marked summary then cited, with its section, and a summary --json row', () async {
      final index = await indexWith({
        'docs/prds/PROJECT.md':
            '---\nowner: Owner\n---\n\n# Project context\n\n## Project name\n'
            'Login demo; see [results](../measurements/fewer_resets/MEASUREMENT.md#results).\n',
        'docs/measurements/fewer_resets/MEASUREMENT.md':
            '# Fewer resets\n\n## Scope\n- Resets per week.\n\n## Results\n'
            'Newest first.\n\n| Date | Run | Met |\n|---|---|---|\n| 2026-11-14 | 2 | no |\n| 2026-11-01 | 1 | no |\n',
      });
      final answer = answerContext(
        index,
        pickBundle(index, ['project'], BundleMode.implement, noProject: false),
        targets: ['project'],
      );
      expectPlaced(answer);
      expectIndexLine(
        answer,
        r'- measurement:fewer_resets · \d+-\d+ · summary · cited results · results \d+',
      );
      final docs = bundleIndexJson(answer, '/p')['docs']! as List;
      final row =
          docs.firstWhere((d) => (d as Map)['name'] == 'fewer_resets') as Map;
      expect(row['summary'], isTrue);
      expect(row['cited'], isTrue);
      expect((row['sections'] as List).single, containsPair('key', 'results'));
    });
    test('over budget: no doc text, no entry', () async {
      final index = await indexWith();
      final answer = answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.implement,
          noProject: false,
        ),
        targets: ['login/email_login'],
        budget: 1,
      );
      expect(answer.exitStatus, 1);
      expect(answer.entries, isEmpty);
    });
  });

  group('ancestor spec pieces in the index and its --json', () {
    const apiPath = 'docs/specs/f01_login/API.md';
    const domainPath = 'docs/specs/f01_login/DOMAIN.md';
    const frPath =
        'docs/prds/features/f01_login/us01_email_login/fr01_validate_credentials.md';

    Future<ContextAnswer> designLogin({required bool split}) async {
      final index = await indexWith({
        frPath:
            '# Validate credentials\n\n## Statement\nThe system shall check '
            'the email, by [INV-1](../../../../specs/f01_login/DOMAIN.md#invariants).\n',
        domainPath:
            '# Login domain\n\n## Invariants\n- **INV-1** An account has an email.\n'
            '- **INV-2** An account has a password.\n',
        apiPath:
            '# Login API\n\n## FR trace\n| FR | Operation |\n|----|-----------|\n'
            '| [validate](../../prds/features/f01_login/us01_email_login/fr01_validate_credentials.md) | `signIn` |\n'
            '| other | `signOut` |\n',
      });
      return answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.design,
          noProject: false,
        ),
        targets: ['login/email_login'],
        split: split,
      );
    }

    List<Map<String, Object?>> docsOf(
      Map<String, Object?> json,
      String name,
    ) => [
      for (final doc in (json['docs']! as List).cast<Map<String, Object?>>())
        if (doc['name'] == name) doc,
    ];

    test('the read-first index lists an outbound piece as cited and an inbound one as cites', () async {
      final answer = await designLogin(split: true);
      final lines = bundleIndex(answer, '/p', refsPath: '/p.refs').split('\n');

      expect(
        lines.where(
          RegExp(r'^- rulebook:login · \d+-\d+ · cited invariants \[INV-1\]')
              .hasMatch,
        ),
        hasLength(1),
      );
      expect(
        lines.where(
          RegExp(r'^- api:login · \d+-\d+ · cites fr_trace').hasMatch,
        ),
        hasLength(1),
      );
    });
    test("a head piece's index line ends cites with no key", () async {
      final index = await indexWith({
        domainPath:
            '# Login domain\n\nThis doc backs [validate](../../prds/features/f01_login/us01_email_login/fr01_validate_credentials.md).\n\n'
            '## Invariants\n- **INV-1** An account has an email.\n',
      });
      final answer = answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.design,
          noProject: false,
        ),
        targets: ['login/email_login'],
        split: true,
      );
      final lines = bundleIndex(answer, '/p', refsPath: '/p.refs').split('\n');

      expect(
        lines.where(RegExp(r'^- rulebook:login · \d+-\d+ · cites$').hasMatch),
        hasLength(1),
      );
    });
    test('the out json marks an inbound piece cites and not cited', () async {
      final answer = await designLogin(split: true);
      final json = bundleIndexJson(answer, '/p', refsPath: '/p.refs');

      final [inbound] = docsOf(
        json,
        'login',
      ).where((doc) => doc['docType'] == 'api').toList();
      expect(inbound, containsPair('cited', false));
      expect(inbound, containsPair('cites', true));
      expect(inbound, isNot(contains('section')));
      expect(inbound, isNot(contains('item')));
      final [outbound] = docsOf(
        json,
        'login',
      ).where((doc) => doc['docType'] == 'rulebook').toList();
      expect(outbound, containsPair('cited', true));
      expect(outbound, isNot(contains('cites')));
    });
    test('a whole-doc append goes to the refs file, its index line carrying no summary mark and listing its sections', () async {
      final docs = await indexWith();
      final answer = answerContext(
        docs,
        pickBundle(
          docs,
          ['login/email_login'],
          BundleMode.design,
          noProject: false,
        ),
        targets: ['login/email_login'],
        split: true,
      );
      final parts = bundleIndex(
        answer,
        '/p',
        refsPath: '/p.refs',
      ).split('/p.refs <==\n');
      List<String> linesOf(String text) => [
        for (final line in text.split('\n'))
          if (line.startsWith('- reference:password_rules')) line,
      ];

      expect(linesOf(parts.first), isEmpty);
      expect(answer.text, isNot(contains('reference:password_rules')));
      expect(linesOf(parts.last), hasLength(1));
      // The reference's one section is keyed `summary`; it is the section
      // list here, not the summary mark, which would sit before `cited`.
      final refsLines = answer.refs!.text.split('\n');
      final headerAt = refsLines.indexOf('## Summary {#summary}') + 1;
      expect(headerAt, greaterThan(1));
      expect(
        linesOf(parts.last).single,
        matches(
          '^- reference:password_rules · \\d+-\\d+ · cited · summary $headerAt\$',
        ),
      );
    });
    test('the refs file holds the domain and the api whole, indexed with no cited or cites mark', () async {
      final answer = await designLogin(split: true);
      final index = bundleIndex(answer, '/p', refsPath: '/p.refs');
      final refsLines = index.split('/p.refs <==\n').last.split('\n');

      expect(
        answer.refs!.text,
        allOf(
          contains('- **INV-2** An account has a password.'),
          contains('| other | `signOut` |'),
        ),
        reason: 'the unlinked invariant and row print too',
      );
      final firstLines = index.split('/p.refs <==\n').first.split('\n');
      expect(
        firstLines.where(
          RegExp(r'^- rulebook:login · \d+-\d+ · cited invariants \[INV-1\]')
              .hasMatch,
        ),
        hasLength(1),
      );
      expect(
        firstLines.where(
          RegExp(r'^- api:login · \d+-\d+ · cites fr_trace').hasMatch,
        ),
        hasLength(1),
      );
      final json = bundleIndexJson(answer, '/p', refsPath: '/p.refs');
      final api = (json['docs']! as List)
          .cast<Map<String, Object?>>()
          .singleWhere((d) => d['name'] == 'login' && d['docType'] == 'api');
      expect(api, containsPair('cited', false));
      expect(api, containsPair('cites', true));
      for (final type in ['rulebook', 'api']) {
        final lines = refsLines.where((l) => l.startsWith('- $type:login'));
        expect(lines, hasLength(1), reason: type);
        expect(lines.single, matches(RegExp('^- $type:login · \\d+-\\d+')));
        expect(lines.single, isNot(contains('cite')), reason: type);
      }
    });
    test('a --code design bundle written with --out lists no piece, and each spec doc prints whole', () async {
      final project = await writeLoginProject(
        extra: {
          ...loginRecords,
          frPath:
              '# Validate credentials\n\n## Statement\nThe system shall check '
              'the email, by [INV-1](../../../../specs/f01_login/DOMAIN.md#invariants).\n',
          domainPath:
              '# Login domain\n\n## Invariants\n- **INV-1** An account has an email.\n'
              '- **INV-2** An account has a password.\n',
          apiPath:
              '# Login API\n\n## FR trace\n| FR | Operation |\n|----|-----------|\n'
              '| [validate](../../prds/features/f01_login/us01_email_login/fr01_validate_credentials.md) | `signIn` |\n'
              '| other | `signOut` |\n',
        },
      );
      final session = openSession(project);
      addTearDown(session.close);
      const path = 'app/lib/src/login/credential_validator.dart';
      final bundle = pickCodeBundle(
        session.index,
        resolveCodePath(
          path,
          workingDirectory: project,
          targets: session.project.targets,
          codeRootOf: session.project.codeRootOf,
          projectRoot: session.project.projectRoot,
          reachedFromProjectRoot: (_) => false,
        ),
        BundleMode.design,
        noProject: false,
      );

      final answer = answerCodeContext(
        session.index,
        bundle,
        label: path,
        split: true,
      );

      final entries = [...answer.entries, ...?answer.refs?.entries];
      expect(
        entries.where(
          (e) =>
              e.kind == BundleEntryKind.cites ||
              (e.kind == BundleEntryKind.cited &&
                  {'rulebook', 'api'}.contains(e.doc.docTypeId)),
        ),
        isEmpty,
        reason: 'no ancestor spec piece',
      );
      final wholeSpecs = [
        for (final e in entries)
          if (e.kind == BundleEntryKind.doc &&
              {'rulebook', 'api'}.contains(e.doc.docTypeId))
            e.doc.docTypeId,
      ];
      expect(wholeSpecs, unorderedEquals(['rulebook', 'api']));
      final text = '${answer.text}${answer.refs?.text}';
      expect(text, contains('- **INV-2** An account has a password.'));
      expect(text, contains('| other | `signOut` |'));
    });
    test('a design json call with no out lists no piece', () async {
      final answer = await designLogin(split: false);

      expect(
        answer.entries.where((e) => e.kind == BundleEntryKind.cites),
        isEmpty,
      );
      final docs = (answer.json['docs']! as List).cast<Map<String, Object?>>();
      final ancestors = docs.where((doc) => doc['name'] == 'login').toList();
      expect(
        ancestors.map((doc) => doc['docType']),
        containsAll(['api', 'rulebook']),
      );
      for (final doc in ancestors) {
        expect(doc, isNot(contains('cites')));
        expect(doc, isNot(contains('cited')));
        expect(doc, isNot(contains('item')));
      }
    });
  });

  group('the verification matrix of a design record goes to the refs file', () {
    const recordPath = '.specstone/records/f01_login/IMPLEMENTATION.md';
    const matrixRow =
        '- email_login/validate_credentials E01: `a wrong password`';
    const matrixHeader = '## Verification matrix {#verification_matrix}';
    const recordName = 'implementation:login';

    String record({required bool hasMatrix}) =>
        "---\nstatuses:\n  - 'email_login:planned'\n---\n\n"
        '# Login implementation\n\n'
        '${hasMatrix ? '## Verification matrix\n\n$matrixRow\n' : ''}';

    Future<ContextAnswer> answerOf(
      String target,
      BundleMode mode, {
      required bool split,
      bool hasMatrix = true,
      Map<String, String> extra = const {},
    }) async {
      final index = await indexWith({
        recordPath: record(hasMatrix: hasMatrix),
        ...extra,
      });
      return answerContext(
        index,
        pickBundle(index, [target], mode, noProject: false),
        targets: [target],
        split: split,
      );
    }

    test('a design --out bundle holds the section only in the refs file, at the record place, unmarked', () async {
      final answer = await answerOf('login', BundleMode.design, split: true);

      final readFirst = answer.text;
      final refs = answer.refs!;
      expect(readFirst, isNot(contains(matrixHeader)));
      expect(readFirst, isNot(contains(matrixRow)));
      expect(readFirst, contains('# Login implementation'));
      expect(readFirst, contains("- 'email_login:planned'"));
      expect(
        refs.text,
        contains(
          '==> $recordName · .specstone/records/f01_login/IMPLEMENTATION.md <==\n'
          '$matrixHeader\n\n$matrixRow',
        ),
      );
      final refsList = refs.text
          .split('\n')
          .skipWhile((line) => !line.startsWith('==> bundle: '))
          .toList();
      expect(refsList, contains('- $recordName'));
      expect(refsList, isNot(contains('- $recordName · moved')));
      final recordEntry = refs.entries.singleWhere(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'implementation',
      );
      expect(recordEntry.moved, isFalse);
      expect(recordEntry.sections.map((s) => s.key), ['verification_matrix']);
      final header = bundleIndex(
        answer,
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      ).split('\n').singleWhere((l) => l.contains('b.refs.txt <=='));
      expect(header, isNot(contains('moved')));
    });
    test('a tiered record the read-first file keeps holds no matrix there, the section is in refs once', () async {
      final answer = await answerOf(
        'signup',
        BundleMode.design,
        split: true,
        extra: {
          '.specstone/templates/implementation.yaml': 'bundle: [design]\n',
        },
      );

      const namingLine =
          '==> $recordName · .specstone/records/f01_login/IMPLEMENTATION.md <==';
      expect(answer.text.split('\n'), contains(namingLine));
      expect(answer.text, contains('# Login implementation'));
      expect(answer.text, isNot(contains(matrixHeader)));
      expect(answer.refs!.text, contains('$namingLine\n$matrixHeader\n'));
      expect(
        answer.refs!.text.split('\n').where((l) => l == namingLine),
        hasLength(1),
      );
      expect(answer.refs!.text, isNot(contains('# Login implementation')));
      final refsEntries = answer.refs!.entries.where(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'implementation',
      );
      expect(refsEntries, hasLength(1));
      expect(refsEntries.single.moved, isFalse);
    });
    test('a tiered record the fill moves goes to refs whole, listed once and marked moved', () async {
      final answer = await answerOf(
        'signup',
        BundleMode.design,
        split: true,
        extra: {
          '.specstone/templates/implementation.yaml': 'bundle: [design]\n',
          recordPath:
              '${record(hasMatrix: true)}\n## Notes\n${'word ' * 20000}\n',
        },
      );

      const namingLine =
          '==> $recordName · .specstone/records/f01_login/IMPLEMENTATION.md <==';
      expect(answer.text, isNot(contains(namingLine)));
      expect(answer.text, isNot(contains(matrixHeader)));
      final refs = answer.refs!.text.split('\n');
      expect(refs.where((l) => l == namingLine), hasLength(1));
      expect(refs, contains('# Login implementation'));
      expect(refs, contains(matrixHeader));
      expect(refs.where((l) => l == '- $recordName · moved'), hasLength(1));
      final entries = answer.refs!.entries.where(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'implementation',
      );
      expect(entries, hasLength(1));
      expect(entries.single.moved, isTrue);
    });
    test('the refs file holds the record naming line once, and the read-first file once', () async {
      final answer = await answerOf('login', BundleMode.design, split: true);

      const namingLine =
          '==> $recordName · .specstone/records/f01_login/IMPLEMENTATION.md <==';
      for (final text in [answer.text, answer.refs!.text]) {
        expect(text.split('\n').where((l) => l == namingLine), hasLength(1));
      }
    });
    test('implement --out, and design with no --out, print the section where it was', () async {
      final implement = await answerOf(
        'login/email_login',
        BundleMode.implement,
        split: true,
      );
      final unsplit = await answerOf('login', BundleMode.design, split: false);

      expect(implement.text, contains(matrixHeader));
      expect(implement.text, contains(matrixRow));
      expect(implement.refs!.text, isNot(contains(matrixHeader)));
      expect(unsplit.text, contains('$matrixHeader\n\n$matrixRow'));
    });
    test('a record a design bundle already holds in the refs file lists once, unmarked, with its matrix section inside', () async {
      final project = await writeLoginProject(
        extra: {
          ...loginRecords,
          recordPath:
              '${loginRecords[recordPath]!}\n## Verification matrix\n\n'
              '$matrixRow\n\n## Notes\n${'word ' * 20000}\n',
        },
      );
      final session = openSession(project);
      addTearDown(session.close);
      const path = 'app/lib/src/login/credential_validator.dart';
      final answer = answerCodeContext(
        session.index,
        pickCodeBundle(
          session.index,
          resolveCodePath(
            path,
            workingDirectory: project,
            targets: session.project.targets,
            codeRootOf: session.project.codeRootOf,
            projectRoot: session.project.projectRoot,
            reachedFromProjectRoot: (_) => false,
          ),
          BundleMode.design,
          noProject: false,
        ),
        label: path,
        split: true,
      );

      const namingLine =
          '==> $recordName · .specstone/records/f01_login/IMPLEMENTATION.md <==';
      expect(answer.text, isNot(contains(namingLine)));
      expect(
        answer.refs!.text.split('\n').where((l) => l == namingLine),
        hasLength(1),
      );
      expect(answer.refs!.text, contains('$matrixHeader\n\n$matrixRow'));
      final entries = answer.refs!.entries.where(
        (e) => e.doc.name == 'login' && e.doc.docTypeId == 'implementation',
      );
      expect(entries, hasLength(1));
      expect(entries.single.moved, isFalse);
      final list = answer.refs!.text
          .split('\n')
          .skipWhile((line) => !line.startsWith('==> bundle: '))
          .where((line) => line.startsWith('- $recordName'));
      expect(list, ['- $recordName']);
    });
    test('a design bundle with no record, or a record with no matrix section, writes the same files as before', () async {
      final noMatrix = await answerOf(
        'login',
        BundleMode.design,
        split: true,
        hasMatrix: false,
      );
      final noRecord = await answerOf('signup', BundleMode.design, split: true);

      for (final answer in [noMatrix, noRecord]) {
        expect(
          answer.refs!.entries.where(
            (e) => e.doc.docTypeId == 'implementation',
          ),
          isEmpty,
        );
        expect(answer.text, isNot(contains('verification_matrix')));
        expect(answer.refs!.text, isNot(contains('verification_matrix')));
      }
      expect(noMatrix.text, contains('# Login implementation'));
    });
  });

  group('cited-by parts of a split design answer', () {
    const domain = 'docs/specs/f01_login/DOMAIN.md';
    const domainName = 'rulebook:login';
    const link = '../f01_login/DOMAIN.md';
    const guide = 'docs/specs/topics/guide.md';

    /// Returns the split design answer on a guide that cites the login domain
    /// by [links], over a domain whose Entities section holds [entities].
    Future<ContextAnswer> splitWith(
      String links, {
      String entities = '### Account\nOne per email.\n',
    }) async {
      final index = await indexWith({
        domain:
            '# Login domain\n\n## Entities\n$entities\n## Invariants\n'
            '- **INV-1** An account locks after five failures.\n',
        guide: '# Guide\n\n## Purpose\n$links\n',
      });
      return answerContext(
        index,
        pickBundle(
          index,
          ['login/email_login'],
          BundleMode.design,
          noProject: false,
        ),
        targets: ['login/email_login'],
        split: true,
      );
    }

    /// Returns the cited-by parts of [answer]'s refs file that cite the domain.
    List<BundleEntry> domainParts(ContextAnswer answer) => [
      for (final e in answer.refs!.entries)
        if (e.kind == BundleEntryKind.citedBy &&
            e.doc.docPath == 'specs/f01_login/DOMAIN.md')
          e,
    ];

    /// Returns the naming line of the one cited-by part of the domain and the
    /// stdout index line that lists it.
    ({String naming, String listed}) lineOf(ContextAnswer answer) {
      final refs = answer.refs!;
      final entry = domainParts(answer).single;
      final index = bundleIndex(answer, '/p/b.txt', refsPath: '/p/b.refs.txt');
      return (
        naming: refs.text.split('\n')[entry.first - 1],
        listed: index
            .split('\n')
            .singleWhere(
              (l) => l.startsWith(
                '- $domainName · ${entry.first}-${entry.last} · ',
              ),
            ),
      );
    }

    test('a section part names its section and lists as #key', () async {
      final answer = await splitWith('See [entities]($link#entities).');

      final (:naming, :listed) = lineOf(answer);
      expect(
        naming,
        '==> $domainName · specs/f01_login/DOMAIN.md#entities · cited by <==',
      );
      expect(listed, matches(RegExp(r' · cited by \[#entities\]$')));
      expect(
        answer.refs!.text,
        contains('$naming\n  · cited by charter:guide#purpose\n'),
      );
      final entry = domainParts(answer).single;
      expect((entry.sectionKey, entry.itemId), ('entities', null));
    });

    test(
      'a whole-doc part names the doc alone and lists with no mark',
      () async {
        final answer = await splitWith('See [the domain]($link).');

        final (:naming, :listed) = lineOf(answer);
        expect(
          naming,
          '==> $domainName · specs/f01_login/DOMAIN.md · cited by <==',
        );
        expect(listed, matches(RegExp(r' · \d+-\d+ · cited by$')));
        final entry = domainParts(answer).single;
        expect((entry.sectionKey, entry.itemId), (null, null));
      },
    );

    test('a block part lists like an item', () async {
      final answer = await splitWith('See [an account]($link#account).');

      final (:naming, :listed) = lineOf(answer);
      expect(
        naming,
        '==> $domainName · specs/f01_login/DOMAIN.md#entities · block account · cited by <==',
      );
      expect(listed, matches(RegExp(r' · cited by \[account\]$')));
    });

    test('no cited-by part for a section left unprinted', () async {
      final answer = await splitWith(
        'See [entities]($link#entities).',
        entities: 'N/A — no entities yet\n',
      );

      expect(domainParts(answer), isEmpty);
      expect(answer.refs!.text, isNot(contains('cited by charter:guide')));
    });
  });

  group('answerBundleFile refuses a path under .specstone/', () {
    test('the config is refused and its bytes stay whole', () async {
      final project = await writeLoginProject();
      final config = File('${project.path}/.specstone/config.yaml');
      final before = config.readAsBytesSync();
      final session = openSession(project);
      addTearDown(session.close);
      final answer = answerContext(
        session.index,
        pickBundle(
          session.index,
          ['login/email_login'],
          BundleMode.implement,
          noProject: false,
        ),
        targets: ['login/email_login'],
      );
      expect(
        () => answerBundleFile(
          answer,
          config,
          project: session.project,
          isBare: false,
        ),
        throwsA(
          isA<RenderFault>()
              .having(
                (fault) => fault.code,
                'code',
                RenderFaultCode.outputNotWritable,
              )
              .having(
                (fault) => fault.message,
                'message',
                'the output path is inside .specstone/ but outside its '
                    'bundles/ and reports/',
              ),
        ),
      );
      expect(config.readAsBytesSync(), before);
    });
  });

  group('answerBundleFile writes the two files of a split answer', () {
    ContextAnswer splitAnswer(DocIndex index) => answerContext(
      index,
      pickBundle(
        index,
        ['login/email_login'],
        BundleMode.implement,
        noProject: false,
      ),
      targets: ['login/email_login'],
      split: true,
    );

    test('both files are written, and the reply indexes both by canonical path', () async {
      final project = await writeLoginProject();
      final session = openSession(project);
      addTearDown(session.close);
      final answer = splitAnswer(session.index);
      final file = File('${project.path}/out/b.txt');
      final reply = answerBundleFile(
        answer,
        file,
        project: session.project,
        isBare: false,
      );
      final refs = File('${project.path}/out/b.refs.txt');
      expect(file.readAsStringSync(), answer.text);
      final original = answer.refs!;
      final originalLines = original.text.split('\n');
      final blocksEnd = original.entries.last.last;
      final count = original.entries.length;
      final written = refs.readAsStringSync().split('\n');
      for (final (i, entry) in original.entries.indexed) {
        final first = entry.first + count + 1;
        final last = entry.last + count + 1;
        expect(written[i], startsWith('- ${entry.name} · $first-$last'));
      }
      final tokens = tokenSizeOf(refs.readAsStringSync());
      expect(written.skip(count), [
        '',
        ...originalLines.take(blocksEnd),
        '==> bundle: ${docCountOf(original.entries)} docs, $tokens tokens <==',
        ...originalLines.skip(blocksEnd + 1),
      ]);
      final shown = file.resolveSymbolicLinksSync();
      expect(reply.text, contains(' lines · $shown <==\n'));
      expect(
        reply.text,
        contains(' lines · ${refs.resolveSymbolicLinksSync()} <==\n'),
      );
      final json = reply.json;
      expect((json['refs']! as Map)['out'], refs.resolveSymbolicLinksSync());
    });

    test('the read plan is not written into the file', () async {
      final project = await writeLoginProject();
      final session = openSession(project);
      addTearDown(session.close);
      final answer = splitAnswer(session.index);
      final file = File('${project.path}/out/b.txt');
      final reply = answerBundleFile(
        answer,
        file,
        project: session.project,
        isBare: false,
      );
      final written = file.readAsStringSync();
      expect(written, answer.text);
      expect(written, isNot(contains('read whole')));
      final lines = const LineSplitter().convert(written).length;
      expect(
        reply.text,
        contains(
          '==> bundle: ${docCountOf(answer.entries)} docs, '
          '${answer.tokens} tokens, $lines lines · ',
        ),
      );
      expect(reply.text, contains('\nread whole, in 1 read: lines 1-$lines\n'));
    });

    test(
      'a line over the limit warns once with its line, path, and size',
      () async {
        final project = await writeLoginProject();
        final session = openSession(project);
        addTearDown(session.close);
        final text = 'a\n${_lineOf(100000)}\nb\n';
        final answer = ContextAnswer(
          text: text,
          json: {'for': BundleMode.design.wire},
          entries: [_entryOf('d0', 1, 3)],
          tokens: tokenSizeOf(text),
        );
        final file = File('${project.path}/out/b.txt');
        final reply = answerBundleFile(
          answer,
          file,
          project: session.project,
          isBare: false,
        );
        final shown = file.resolveSymbolicLinksSync();
        const tail = 'est. tokens, more than one read holds';
        final budget =
            'the read-first file holds ${tokenSizeOf(text)} est. tokens, more '
            'than one read of 20000; the read plan reads it in 3 ranges';
        expect(reply.warnings, ['line 2 of $shown holds 100000 $tail', budget]);
        expect(
          reply.text,
          contains('read whole, in 3 reads: lines 1-1, lines 2-2, lines 3-3\n'),
        );
      },
    );

    test(
      'a line of 80003 runes warns with the est. tokens its line feed adds',
      () async {
        final project = await writeLoginProject();
        final session = openSession(project);
        addTearDown(session.close);
        final text = 'a\n${'x' * 80003}\nb\n';
        final answer = ContextAnswer(
          text: text,
          json: {'for': BundleMode.design.wire},
          entries: [_entryOf('d0', 1, 3)],
          tokens: tokenSizeOf(text),
        );
        final file = File('${project.path}/out/b.txt');
        final reply = answerBundleFile(
          answer,
          file,
          project: session.project,
          isBare: false,
        );
        final shown = file.resolveSymbolicLinksSync();
        expect(
          reply.warnings.first,
          'line 2 of $shown holds 20001 est. tokens, more than one read holds',
        );
      },
    );

    test(
      'a refs path that is the read-first file is refused and writes nothing',
      () async {
        final project = await writeLoginProject();
        final session = openSession(project);
        addTearDown(session.close);
        final out = Directory('${project.path}/out')..createSync();
        final file = File('${out.path}/b.txt')..writeAsStringSync('mine\n');
        Link('${out.path}/b.refs.txt').createSync(file.path);
        expect(
          () => answerBundleFile(
            splitAnswer(session.index),
            file,
            project: session.project,
            isBare: false,
          ),
          throwsA(
            isA<RenderFault>()
                .having(
                  (fault) => fault.code,
                  'code',
                  RenderFaultCode.outputNotWritable,
                )
                .having(
                  (fault) => fault.message,
                  'message',
                  'the refs file is the read-first file',
                ),
          ),
        );
        expect(file.readAsStringSync(), 'mine\n');
      },
      skip: Platform.isWindows ? 'a link needs a privilege on Windows' : null,
    );

    test('a refs path the writer refuses writes neither file', () async {
      final project = await writeLoginProject();
      final session = openSession(project);
      addTearDown(session.close);
      final bundles = Directory('${project.path}/.specstone/bundles')
        ..createSync(recursive: true);
      final config = File('${project.path}/.specstone/config.yaml');
      final before = config.readAsBytesSync();
      Link('${bundles.path}/b.refs.txt').createSync(config.path);
      final file = File('${bundles.path}/b.txt');
      expect(
        () => answerBundleFile(
          splitAnswer(session.index),
          file,
          project: session.project,
          isBare: false,
        ),
        throwsA(
          isA<RenderFault>().having(
            (fault) => fault.code,
            'code',
            RenderFaultCode.outputNotWritable,
          ),
        ),
      );
      expect(file.existsSync(), isFalse);
      expect(config.readAsBytesSync(), before);
    }, skip: Platform.isWindows ? 'a link needs a privilege on Windows' : null);
  });

  group('the read-first header and budget', () {
    final stdoutHeader = RegExp(
      r'^==> bundle: (\d+) docs, (\d+) tokens, (\d+) lines · (.+) <==$',
    );

    List<RegExpMatch> headersOf(String stdout) => [
      for (final line in stdout.split('\n')) ?stdoutHeader.firstMatch(line),
    ];

    test('the header counts the whole file as written', () async {
      for (final mode in [BundleMode.implement, BundleMode.design]) {
        final project = await writeLoginProject();
        final session = openSession(project);
        addTearDown(session.close);
        final answer = answerContext(
          session.index,
          pickBundle(
            session.index,
            ['login/email_login'],
            mode,
            noProject: false,
          ),
          targets: ['login/email_login'],
          split: true,
        );
        final reply = answerBundleFile(
          answer,
          File('${project.path}/out/b.txt'),
          project: session.project,
          isBare: false,
        );
        final headers = headersOf(reply.text);
        expect(headers, hasLength(3), reason: mode.wire);
        for (final header in headers.take(2)) {
          final text = File(header.group(4)!).readAsStringSync();
          final tokens = header.group(2);
          expect(tokens, '${tokenSizeOf(text)}', reason: header.group(0));
          expect(
            text,
            contains(
              '==> bundle: ${header.group(1)} docs, $tokens tokens <==\n',
            ),
            reason: header.group(0),
          );
        }
      }
    });

    test('a read-first file one token past the limit reads in 2 ranges and warns so', () async {
      final project = await writeLoginProject();
      final session = openSession(project);
      addTearDown(session.close);
      const limit = readRangeTokenLimit;
      final head = 'x' * 10;
      final text = '$head\n${'x' * (4 * (limit + 1) - head.length - 2)}\n';
      final answer = ContextAnswer(
        text: text,
        json: {'for': BundleMode.design.wire},
        entries: [_entryOf('d0', 1, 1), _entryOf('d1', 2, 2)],
        tokens: tokenSizeOf(text),
      );
      expect(answer.tokens, limit + 1);
      final reply = answerBundleFile(
        answer,
        File('${project.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );

      expect(
        reply.text,
        contains('read whole, in 2 reads: lines 1-1, lines 2-2\n'),
      );
      const warning =
          'the read-first file holds ${limit + 1} est. tokens, more than one '
          'read of $limit; the read plan reads it in 2 ranges';
      expect(reply.warnings, [warning]);
    });

    test('an over-budget target set sends every tier part to refs and warns once', () async {
      // A story and its FR of about 15,000 est. tokens each, so the target
      // set passes one read and each part fits one.
      const half = 15000;
      final project = await writeNestedProject(
        extra: {
          'docs/$cartAdd':
              '# Agent adds an item\n\n## Use Case\nAdd it.\n${_lineOf(half)}\n',
          'docs/$cartAddFr':
              '# Check the stock\n\n## Statement\nThe system shall refuse it.\n'
              '${_lineOf(half)}\n',
        },
      );
      final session = openSession(project);
      addTearDown(session.close);
      const story = 'shop/cart/add_item';
      final answer = answerContext(
        session.index,
        pickBundle(
          session.index,
          [story],
          BundleMode.implement,
          noProject: false,
        ),
        targets: [story],
        split: true,
      );
      final file = File('${project.path}/out/b.txt');
      final reply = answerBundleFile(
        answer,
        file,
        project: session.project,
        isBare: false,
      );

      Set<String> docsOf(BundleText text) => {
        for (final entry in text.entries)
          if (entry.kind == BundleEntryKind.doc) entry.doc.docPath,
      };
      expect(docsOf(answer.readFirst), {
        shopFeature,
        cartFeature,
        cartAdd,
        cartAddFr,
      });
      expect(docsOf(answer.refs!), contains(cartDomain));
      expect(readPlanOf(answer.readFirst).ranges, hasLength(2));
      final tokens = headersOf(reply.text).first.group(2);
      expect(tokens, '${tokenSizeOf(file.readAsStringSync())}');
      final warning =
          'the read-first file holds $tokens est. tokens, more than one read of '
          '$readRangeTokenLimit; the read plan reads it in 2 ranges';
      expect(reply.warnings, [warning]);
    });
  });

  group('the implement refs file opens with its own index', () {
    final stdoutHeader = RegExp(
      r'^==> bundle: (\d+) docs, (\d+) tokens, (\d+) lines · (.+) <==$',
    );

    ContextAnswer answerOf(
      DocIndex index,
      BundleMode mode, {
      bool noProject = false,
    }) => answerContext(
      index,
      pickBundle(index, ['login/email_login'], mode, noProject: noProject),
      targets: ['login/email_login'],
      split: true,
    );

    /// Writes [mode]'s files for the login project and returns the refs
    /// file's lines, the stdout reply, and the answer that was written.
    Future<_WrittenRefs> written(
      BundleMode mode, {
      bool noProject = false,
      Map<String, String> extra = _layoutDocs,
    }) async {
      final project = await writeLoginProject(extra: extra);
      final session = openSession(project);
      addTearDown(session.close);
      final answer = answerOf(session.index, mode, noProject: noProject);
      final reply = answerBundleFile(
        answer,
        File('${project.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );
      return _WrittenRefs(
        lines: File('${project.path}/out/b.refs.txt').readAsLinesSync(),
        reply: reply,
        answer: answer,
      );
    }

    test('implement stdout prints the refs header line and the refs read plan line right after it', () {
      final index = bundleIndex(
        _splitOf(2, 3, mode: BundleMode.implement),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(
        index,
        '==> bundle: 2 docs, 7 tokens, 4 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-4\n'
        '- fr:d0 · 1-1 · statement 1\n'
        '- fr:d1 · 3-3 · statement 3\n'
        '==> bundle: 3 docs, 7 tokens, 6 lines · /p/b.refs.txt <==\n'
        'read whole, in 1 read: lines 1-6\n'
        '==> bundle: 2 docs, 7 tokens, 4 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-4\n',
      );
    });

    test('design prints the refs read plan line right after the refs header, before its index lines', () {
      final index = bundleIndex(
        _splitOf(2, 3, mode: BundleMode.design),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(
        index,
        contains(
          '==> bundle: 3 docs, 7 tokens, 6 lines · /p/b.refs.txt <==\n'
          'read whole, in 1 read: lines 1-6\n'
          '- fr:r0 · 1-1 · statement 1\n',
        ),
      );
    });

    test('review prints no refs plan line after its refs header', () {
      final index = bundleIndex(
        _splitOf(2, 3, mode: BundleMode.review),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(
        index,
        '==> bundle: 2 docs, 7 tokens, 4 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-4\n'
        '- fr:d0 · 1-1 · statement 1\n'
        '- fr:d1 · 3-3 · statement 3\n'
        '==> bundle: 3 docs, 7 tokens, 6 lines · /p/b.refs.txt <==\n'
        '==> bundle: 2 docs, 7 tokens, 4 lines · /p/b.txt <==\n'
        'read whole, in 1 read: lines 1-4\n',
      );
    });

    test('a refs file larger than one read gets two or more ranges, cut as the read-first plan is cut', () {
      final blocks = [
        for (var i = 0; i < 3; i++)
          _blockOf(i, [_lineOf(readRangeTokenLimit ~/ 2)]),
      ];
      final refs = _planFileOf(blocks);
      final index = bundleIndex(
        _splitOf(1, 0, mode: BundleMode.implement, refsFile: refs),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      final plan = readPlanOf(refs);
      expect(plan.ranges.length, greaterThanOrEqualTo(2));
      final starts = {for (final entry in refs.entries) entry.first};
      for (final range in plan.ranges.take(plan.ranges.length - 1)) {
        expect(starts, contains(range.last + 1));
      }
      final line = index
          .split('\n')
          .singleWhere(
            (line) => line.startsWith('read whole, in ${plan.ranges.length} '),
          );
      expect(
        line,
        'read whole, in ${plan.ranges.length} reads: '
        '${plan.ranges.map((r) => 'lines ${r.first}-${r.last}').join(', ')}',
      );
      expect(plan.ranges.last.last, _lineCountOfText(refs));
    });

    test(
      'a refs file with no part gets a plan of one range over every line',
      () {
        const empty = '==> bundle: 0 docs, 0 tokens <==\n';
        final index = bundleIndex(
          _splitOf(
            1,
            0,
            mode: BundleMode.implement,
            refsFile: const BundleText(text: empty, tokens: 0, entries: []),
          ),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        expect(
          index,
          contains(
            '1 lines · /p/b.refs.txt <==\nread whole, in 1 read: lines 1-1\n',
          ),
        );
      },
    );

    test('a query answer prints no refs plan line', () {
      final index = bundleIndex(
        _splitOf(2, 3, mode: BundleMode.query),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(index, isNot(contains('read whole')));
    });

    test('the refs read plan is not written into the refs file', () async {
      final _WrittenRefs(:lines, :reply) = await written(BundleMode.implement);
      final printed = reply.text
          .split('\n')
          .where((line) => line.startsWith('read whole'));
      expect(printed, hasLength(3));
      for (final line in printed) {
        expect(lines, isNot(contains(line)));
      }
    });

    test('each refs head range opens on its doc naming line', () async {
      final _WrittenRefs(:lines, :reply, :answer) = await written(
        BundleMode.implement,
      );
      final head = lines.takeWhile((line) => line.startsWith('- ')).toList();
      expect(head, hasLength(answer.refs!.entries.length));
      expect(lines[head.length], isEmpty);
      for (final line in head) {
        final parsed = RegExp(r'^- (.+?) · (\d+)-(\d+)(?: · (.*))?$')
            .firstMatch(line)!;
        final first = int.parse(parsed.group(2)!);
        final last = int.parse(parsed.group(3)!);
        expect(
          lines[first - 1],
          startsWith('==> ${parsed.group(1)} · '),
          reason: line,
        );
        expect(
          lines[last],
          anyOf('', startsWith('==> bundle: ')),
          reason: line,
        );
        for (final section in RegExp(
          r'[a-z_]+ (\d+)(?=,|$)',
        ).allMatches(parsed.group(4) ?? '')) {
          expect(
            lines[int.parse(section.group(1)!) - 1],
            startsWith('## '),
            reason: line,
          );
        }
      }
    });

    test('the refs header and json count the head', () async {
      final _WrittenRefs(:lines, :reply, :answer) = await written(
        BundleMode.implement,
      );
      final tokens = tokenSizeOf('${lines.join('\n')}\n');
      final header = stdoutHeader.firstMatch(
        reply.text.split('\n').lastWhere((line) => line.contains('.refs.txt')),
      )!;
      expect(header.group(2), '$tokens');
      expect(header.group(3), '${lines.length}');
      final refs = reply.json['refs']! as Map<String, Object?>;
      expect((refs['tokens'], refs['lines']), (tokens, lines.length));
      expect(
        lines.singleWhere((line) => line.startsWith('==> bundle: ')),
        '==> bundle: ${header.group(1)} docs, $tokens tokens <==',
      );
      expect(tokens, greaterThan(answer.refs!.tokens));
    });

    test(
      'the implement cap counts the read-first index and the refs plan line',
      () {
        final fits = bundleIndex(
          _splitOf(195, 150, mode: BundleMode.implement),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        expect(fits, contains('- fr:d194 · 389-389 · statement 389\n'));
        expect(
          fits,
          endsWith(
            '.refs.txt <==\n'
            'read whole, in 1 read: lines 1-300\n'
            '==> bundle: 195 docs, 7 tokens, 390 lines · /p/b.txt <==\n'
            'read whole, in 1 read: lines 1-390\n',
          ),
        );
        final past = bundleIndex(
          _splitOf(196, 150, mode: BundleMode.implement),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        expect(past, isNot(contains('statement')));
        expect(past, contains('- fr:d195 · 391-391\n'));
        expect(
          past,
          endsWith(
            '.refs.txt <==\n'
            'read whole, in 1 read: lines 1-300\n'
            '==> bundle: 196 docs, 7 tokens, 392 lines · /p/b.txt <==\n'
            'read whole, in 1 read: lines 1-392\n',
          ),
        );
      },
    );

    test('a design index past the bound lists no section and keeps the refs plan line', () {
      ContextAnswer designOf(int docs) => _splitOf(
        docs,
        0,
        mode: BundleMode.design,
        refsFile: _fileOf(1, prefix: 'r'),
      );
      const refsPlan = 'read whole, in 1 read: lines 1-2\n';
      final atBound = countedBundleIndex(
        designOf(193),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(const LineSplitter().convert(atBound), hasLength(200));
      expect(atBound, contains(refsPlan));
      final kept = bundleIndex(
        designOf(193),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(kept, contains('- fr:r0 · 1-1 · statement 1\n'));
      final past = bundleIndex(
        designOf(194),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(past, isNot(contains('statement')));
      expect(
        past,
        contains(
          '1 docs, 7 tokens, 2 lines · /p/b.refs.txt <==\n'
          '$refsPlan'
          '- fr:r0 · 1-1\n',
        ),
      );
    });

    test('the counted index of an implement answer holds its refs plan line, so the shared group bound counts it', () {
      final counted = countedBundleIndex(
        _splitOf(2, 3, mode: BundleMode.implement),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      expect(counted, contains('read whole, in 1 read: lines 1-6\n'));
      expect(counted, isNot(contains('/p/b.refs.txt')));
      expect('read whole'.allMatches(counted), hasLength(3));
    });

    test('past the cap the implement refs head still lists sections', () async {
      final project = await writeLoginProject();
      final session = openSession(project);
      addTearDown(session.close);
      final answer = _splitOf(
        201,
        0,
        mode: BundleMode.implement,
        refsFile: _closedRefsOf(3),
      );
      final reply = answerBundleFile(
        answer,
        File('${project.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );
      expect(reply.text, isNot(contains('statement')));
      final lines = File('${project.path}/out/b.refs.txt').readAsLinesSync();
      expect(lines[0], '- fr:r0 · 5-7 · statement 6');
      expect(lines[2], '- fr:r2 · 13-15 · statement 14');
      expect(lines[4], '==> fr:r0 · prds/r0.md <==');
    });

    test('design keeps both indexes on stdout and no head', () async {
      final _WrittenRefs(:lines, :reply, :answer) = await written(
        BundleMode.design,
      );
      expect(lines.join('\n'), answer.refs!.text.trimRight());
      final stdout = reply.text.split('\n');
      final refsHeader = stdout.indexWhere(
        (line) => line.contains('.refs.txt'),
      );
      final first = answer.refs!.entries.first;
      expect(
        stdout
            .skip(refsHeader + 1)
            .any((line) => line.contains(' · ${first.first}-${first.last}')),
        isTrue,
      );
      expect(lines[first.first - 1], startsWith('==> '));
    });

    test(
      'an empty refs file stays the empty closing text with no head',
      () async {
        final project = await writeLoginProject();
        final session = openSession(project);
        addTearDown(session.close);
        const empty = '==> bundle: 0 docs, 0 tokens <==\n';
        final answer = _splitOf(
          2,
          0,
          mode: BundleMode.implement,
          refsFile: const BundleText(text: empty, tokens: 0, entries: []),
        );
        final reply = answerBundleFile(
          answer,
          File('${project.path}/out/b.txt'),
          project: session.project,
          isBare: false,
        );
        final refs = File('${project.path}/out/b.refs.txt');
        expect(refs.readAsStringSync(), empty);
        final lines = const LineSplitter().convert(reply.text);
        expect(
          lines[lines.length - 4],
          endsWith('1 lines · ${refs.resolveSymbolicLinksSync()} <=='),
        );
        expect(lines[lines.length - 3], 'read whole, in 1 read: lines 1-1');
        expect(lines[lines.length - 2], lines.first);
        expect(lines.last, lines[1]);
      },
    );
  });
  group('a part the read-first budget moved is marked moved', () {
    const moved = ' · moved';

    /// Writes the implement files of a story whose docs fill one read, so the
    /// parts after them move to the refs file.
    Future<_WrittenRefs> writtenMoved({
      Set<String> imported = const {},
      Map<String, String> files = const {},
    }) async {
      const half = 15000;
      final project = await writeNestedProject(
        extra: {
          ...files,
          'docs/$cartAdd':
              '# Agent adds an item\n\n## Use Case\nAdd it.\n${_lineOf(half)}\n',
          'docs/$cartAddFr':
              '# Check the stock\n\n## Statement\nThe system shall refuse it.\n'
              '${_lineOf(half)}\n',
        },
      );
      final session = openSession(project);
      addTearDown(session.close);
      const story = 'shop/cart/add_item';
      final answer = answerContext(
        session.index,
        pickBundle(
          session.index,
          [story],
          BundleMode.implement,
          noProject: false,
          importedPaths: imported,
        ),
        targets: [story],
        split: true,
      );
      final reply = answerBundleFile(
        answer,
        File('${project.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );
      return _WrittenRefs(
        lines: File('${project.path}/out/b.refs.txt').readAsLinesSync(),
        reply: reply,
        answer: answer,
      );
    }

    test('a moved part shows the moved mark on its refs index and closing list lines', () async {
      final _WrittenRefs(:lines, :reply, :answer) = await writtenMoved();
      final movedEntries = [
        for (final entry in answer.refs!.entries)
          if (entry.moved) entry,
      ];
      expect(movedEntries, isNotEmpty);
      expect(
        movedEntries.map((entry) => entry.doc.docPath),
        contains(cartDomain),
      );
      final closing = lines.lastIndexWhere(
        (line) => line.startsWith('==> bundle: '),
      );
      final head = lines.takeWhile((line) => line.startsWith('- ')).toList();
      final list = lines.skip(closing + 1).toList();
      expect(head, hasLength(answer.refs!.entries.length));
      for (final section in [head, list]) {
        expect(
          section.where((line) => line.endsWith(moved)),
          hasLength(movedEntries.length),
          reason: section.join('\n'),
        );
      }
      for (final section in [head, list]) {
        expect(
          section.where((line) => line.contains('domain:')),
          everyElement(endsWith(moved)),
        );
      }
    });

    test('a group above a joined part that the fill moves carries the moved mark', () async {
      const group = 'specs/design_system/components/buttons/GROUP.md';
      final _WrittenRefs(:lines, :answer) = await writtenMoved(
        files: {
          '.specstone/config.yaml': softwareDesignSystemConfig(),
          'docs/$group': '# Buttons\n\n## Purpose\n\nGroups the buttons.\n',
          'docs/specs/design_system/components/buttons/primary.md':
              '---\nlifecycle: stable\nfeature: shop/cart\n---\n\n# Button\n\n'
              '## Purpose\n\nWrites one line.\n\n## When to use\n\nOften.\n\n'
              '## Props\n\nNone.\n\n## Examples\n\nOne.\n\n'
              '## Accessibility\n\nMeets the bar.\n',
        },
      );
      final entry = answer.refs!.entries.singleWhere(
        (e) => e.doc.docPath == group,
      );
      expect(entry.summary, isTrue);
      expect(entry.moved, isTrue);
      final head = lines.takeWhile((line) => line.startsWith('- '));
      expect(
        head.singleWhere((line) => line.contains('component_group:')),
        endsWith(moved),
      );
    });

    test('a stub of an imported doc stays in its Split file and is never marked moved', () async {
      final _WrittenRefs(:lines, :answer) = await writtenMoved(
        imported: {cartDomain},
      );
      final stub = answer.entries.singleWhere(
        (entry) => entry.doc.docPath == cartDomain,
      );
      expect(stub.loaded, isTrue);
      expect(stub.moved, isFalse);
      expect(
        answer.refs!.entries.where((e) => e.doc.docPath == cartDomain),
        isEmpty,
      );
      final readFirst = answer.text.split('\n');
      final refs = answer.refs!.text.split('\n');
      final stubName = '${stub.name} · loaded by $stubLoadedBy';
      expect(readFirst, contains(stubLineOf(stub.name, stub.doc.docPath)));
      expect(readFirst, contains('- $stubName'));
      expect(refs, isNot(contains(stubLineOf(stub.name, stub.doc.docPath))));
      expect(refs.where((line) => line.contains(stubName)), isEmpty);
      expect(lines.where((line) => line.contains(stubName)), isEmpty);
    });

    test(
      'the mark stays on a refs index line the index bound leaves no sections',
      () {
        final refs = _fileOf(1, prefix: 'r', moved: {0});
        final index = bundleIndex(
          _splitOf(199, 0, mode: BundleMode.design, refsFile: refs),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        expect(index, isNot(contains('statement')));
        expect(index, contains('- fr:r0 · 1-1$moved\n'));
      },
    );

    test('the implement refs header counts moved parts', () async {
      final refs = _fileOf(3, prefix: 'r', moved: {0, 2});
      expect(
        bundleIndex(
          _splitOf(2, 0, mode: BundleMode.implement, refsFile: refs),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        ),
        endsWith(
          '==> bundle: 3 docs, 7 tokens, 6 lines · 2 moved · /p/b.refs.txt <==\n'
          'read whole, in 1 read: lines 1-6\n'
          '==> bundle: 2 docs, 7 tokens, 4 lines · /p/b.txt <==\n'
          'read whole, in 1 read: lines 1-4\n',
        ),
      );
      expect(
        bundleIndex(
          _splitOf(2, 0, mode: BundleMode.design, refsFile: refs),
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        ),
        contains('==> bundle: 3 docs, 7 tokens, 6 lines · /p/b.refs.txt <==\n'),
      );
      final _WrittenRefs(:lines, :reply, :answer) = await writtenMoved();
      final header = reply.text
          .split('\n')
          .lastWhere((line) => line.contains('.refs.txt'));
      final count = answer.refs!.entries.where((entry) => entry.moved).length;
      expect(
        header,
        matches(RegExp(' · $count moved · .+\\.refs\\.txt <==\$')),
      );
      expect(
        lines.takeWhile((line) => line.startsWith('- ')),
        contains(endsWith(moved)),
      );
    });

    test('a moved refs docs entry carries moved true in json', () {
      final refs = _fileOf(2, prefix: 'r', moved: {1});
      final json = bundleIndexJson(
        _splitOf(1, 0, mode: BundleMode.implement, refsFile: refs),
        '/p/b.txt',
        refsPath: '/p/b.refs.txt',
      );
      final refsJson = json['refs']! as Map<String, Object>;
      expect(refsJson.keys, ['out', 'tokens', 'lines', 'docs', 'reads']);
      final docs = refsJson['docs']! as List;
      expect(docs[0], isNot(contains('moved')));
      expect(docs[1], containsPair('moved', true));
      expect(
        (json['docs']! as List).every(
          (doc) => !(doc as Map).containsKey('moved'),
        ),
        isTrue,
      );
    });

    test('a summary doc in refs carries no moved mark', () async {
      final project = await writeLoginProject(extra: _layoutDocs);
      final session = openSession(project);
      addTearDown(session.close);
      final answer = answerContext(
        session.index,
        pickBundle(
          session.index,
          ['login'],
          BundleMode.design,
          noProject: false,
          summary: true,
        ),
        targets: ['login'],
        split: true,
      );
      final reply = answerBundleFile(
        answer,
        File('${project.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );
      expect(answer.refs!.entries.where((entry) => entry.summary), isNotEmpty);
      expect(answer.refs!.entries.any((entry) => entry.moved), isFalse);
      expect(reply.text, isNot(contains(moved)));
      expect(
        File('${project.path}/out/b.refs.txt').readAsStringSync(),
        isNot(contains(moved)),
      );
    });

    test('a bundle with nothing moved writes no moved mark anywhere', () async {
      for (final mode in [BundleMode.implement, BundleMode.design]) {
        final project = await writeLoginProject(extra: _layoutDocs);
        final session = openSession(project);
        addTearDown(session.close);
        final answer = answerContext(
          session.index,
          pickBundle(
            session.index,
            ['login/email_login'],
            mode,
            noProject: false,
          ),
          targets: ['login/email_login'],
          split: true,
        );
        final reply = answerBundleFile(
          answer,
          File('${project.path}/out/b.txt'),
          project: session.project,
          isBare: false,
        );
        expect(reply.text, isNot(contains('moved')), reason: mode.wire);
        expect(jsonEncode(reply.json), isNot(contains('moved')));
        for (final name in ['b.txt', 'b.refs.txt']) {
          expect(
            File('${project.path}/out/$name').readAsStringSync(),
            isNot(contains(moved)),
            reason: '${mode.wire} $name',
          );
        }
      }
    });
  });

  test('the split puts a joined doc read-first', () async {
    final index = await nestedIndexWith({
      '.specstone/config.yaml': skillPinsConfig(),
      'docs/specs/agents/reviewer.md':
          '---\nfeature:\n  - shop/cart\n---\n\n'
          '# reviewer\n\n## Role\n\nReviews a diff.\n',
    });
    for (final (targets, joined) in [
      (['shop'], 'specs/agents/reviewer.md'),
      (['agent:reviewer'], cartFeature),
    ]) {
      final answer = answerContext(
        index,
        pickBundle(index, targets, BundleMode.design, noProject: false),
        targets: targets,
        split: true,
      );
      List<String> docsOf(BundleText file) => [
        for (final e in file.entries)
          if (e.kind == BundleEntryKind.doc) e.doc.docPath,
      ];
      expect(docsOf(answer.readFirst), contains(joined), reason: '$targets');
      expect(docsOf(answer.refs!), isNot(contains(joined)), reason: '$targets');
    }
  });

  const buttonsGroup = 'specs/design_system/components/buttons/GROUP.md';

  /// The implement answer, split, of `shop/cart/add_item` where one component
  /// naming `shop/cart` brings its group above it.
  Future<ContextAnswer> groupAnswer() async {
    final index = await nestedIndexWith({
      '.specstone/config.yaml': softwareDesignSystemConfig(),
      'docs/$buttonsGroup': '# Buttons\n\n## Purpose\n\nGroups the buttons.\n',
      'docs/specs/design_system/components/buttons/primary.md':
          '---\nlifecycle: stable\nfeature: shop/cart\n---\n\n# Button\n\n'
          '## Purpose\n\nWrites one line.\n\n## When to use\n\nOften.\n\n'
          '## Props\n\nNone.\n\n## Examples\n\nOne.\n\n'
          '## Accessibility\n\nMeets the bar.\n',
    });
    return answerContext(
      index,
      pickBundle(
        index,
        ['shop/cart/add_item'],
        BundleMode.implement,
        noProject: false,
      ),
      targets: ['shop/cart/add_item'],
      split: true,
    );
  }

  test(
    'the split keeps a group above a joined part read-first, as a summary doc',
    () async {
      final answer = await groupAnswer();
      final readFirst = answer.readFirst.entries.where(
        (e) => e.kind == BundleEntryKind.doc && e.doc.docPath == buttonsGroup,
      );
      expect(readFirst.map((e) => e.summary), [true]);
      expect(
        answer.refs!.entries.where((e) => e.doc.docPath == buttonsGroup),
        isEmpty,
      );
    },
  );

  test(
    'a read-first file that keeps a group ends with the summary next-step line',
    () async {
      final answer = await groupAnswer();
      expect(
        answer.readFirst.text.trimRight(),
        endsWith(
          'run: specstone context component_group:buttons --for implement',
        ),
      );
    },
  );

  group('a stub in a saved bundle', () {
    const techStack = 'specs/TECH_STACK.md';
    const project = 'prds/PROJECT.md';
    const mark = ' · loaded by CLAUDE.md';

    ContextAnswer stubAnswer(DocIndex index, Set<String> imported) =>
        answerContext(
          index,
          pickBundle(
            index,
            ['login/email_login'],
            BundleMode.implement,
            noProject: false,
            importedPaths: imported,
          ),
          targets: ['login/email_login'],
          split: true,
        );

    BundleEntry stubOf(BundleText file, String docPath) =>
        file.entries.singleWhere((e) => e.doc.docPath == docPath && e.loaded);

    /// Writes the implement files with [imported] marked and returns the
    /// refs file's lines, the stdout reply, and the answer that was written.
    Future<_WrittenRefs> writtenWith(Set<String> imported) async {
      final root = await writeLoginProject(extra: _layoutDocs);
      final session = openSession(root);
      addTearDown(session.close);
      final answer = stubAnswer(session.index, imported);
      final reply = answerBundleFile(
        answer,
        File('${root.path}/out/b.txt'),
        project: session.project,
        isBare: false,
      );
      return _WrittenRefs(
        lines: File('${root.path}/out/b.refs.txt').readAsLinesSync(),
        reply: reply,
        answer: answer,
      );
    }

    test(
      "a stub's index line ends with its loaded mark and lists no section",
      () async {
        final _WrittenRefs(:lines, :reply, :answer) = await writtenWith({
          techStack,
          project,
        });
        final inFirst = stubOf(answer.readFirst, techStack);
        expect(
          reply.text,
          contains(
            '- ${inFirst.name} · ${inFirst.first}-${inFirst.last}'
            '$mark\n',
          ),
        );
        final inRefs = stubOf(answer.refs!, project);
        final shift = answer.refs!.entries.length + 1;
        expect(
          lines
              .takeWhile((line) => line.startsWith('- '))
              .singleWhere((line) => line.endsWith(mark)),
          '- ${inRefs.name} · ${inRefs.first + shift}-'
          '${inRefs.last + shift}$mark',
        );
        final plain = reply.text
            .split('\n')
            .where((line) => line.startsWith('- ') && !line.endsWith(mark));
        expect(plain, isNotEmpty);
        expect(plain.any((line) => line.contains(' · statement ')), isTrue);
      },
    );

    test("a stub's --out JSON entry carries loadedBy and an empty sections list, with no summary or cited key", () async {
      final _WrittenRefs(:reply, :answer) = await writtenWith({
        techStack,
        project,
      });
      final inFirst = stubOf(answer.readFirst, techStack);
      final inRefs = stubOf(answer.refs!, project);
      final shift = answer.refs!.entries.length + 1;
      Map<String, Object?> docIn(Object? file, String docPath) =>
          ((file! as Map<String, Object?>)['docs']! as List<Object?>)
              .cast<Map<String, Object?>>()
              .singleWhere((d) => d['path'] == docPath);
      Map<String, Object?> expected(BundleEntry e, int shift) => {
        'name': e.doc.name,
        'docType': e.doc.docTypeId,
        'path': e.doc.docPath,
        'lines': [e.first + shift, e.last + shift],
        'tokens': tokenSizeOf(stubLineOf(e.name, e.doc.docPath)),
        'loadedBy': 'CLAUDE.md',
        'sections': <Object?>[],
      };
      expect(docIn(reply.json, techStack), expected(inFirst, 0));
      expect(docIn(reply.json['refs'], project), expected(inRefs, shift));
    });

    test("a stub sits in the file its doc's tier gives, and the refs head lists it", () async {
      final _WrittenRefs(:lines, :answer) = await writtenWith({
        techStack,
        project,
      });
      final inFirst = stubOf(answer.readFirst, techStack);
      final inRefs = stubOf(answer.refs!, project);
      final shift = answer.refs!.entries.length + 1;
      final first = answer.text.split('\n');
      expect(
        first[inFirst.first - 1],
        stubLineOf(inFirst.name, inFirst.doc.docPath),
      );
      expect(
        lines[inRefs.first + shift - 1],
        stubLineOf(inRefs.name, inRefs.doc.docPath),
      );
      expect(
        answer.refs!.entries.where((e) => e.doc.docPath == techStack),
        isEmpty,
      );
      expect(
        lines.takeWhile((line) => line.startsWith('- ')),
        contains(
          '- ${inRefs.name} · ${inRefs.first + shift}-'
          '${inRefs.last + shift}$mark',
        ),
      );
    });

    test(
      'a stub line still prints with its range and mark past the index cap',
      () {
        final base = _fileOf(199);
        final entries = [
          for (final (i, e) in base.entries.indexed)
            if (i == 5) _entryOf('d5', 11, 11, loaded: true) else e,
        ];
        final answer = ContextAnswer(
          text: base.text,
          json: {'for': BundleMode.implement.wire},
          entries: entries,
          tokens: base.tokens,
          refs: _fileOf(1, prefix: 'r'),
        );
        final index = bundleIndex(
          answer,
          '/p/b.txt',
          refsPath: '/p/b.refs.txt',
        );
        expect(index, isNot(contains('statement')));
        expect(index, contains('- fr:d5 · 11-11$mark\n'));
        expect(index, contains('- fr:d198 · 397-397\n'));
      },
    );

    test('each range and header counts the stub as written', () async {
      final _WrittenRefs(:lines, :reply, :answer) = await writtenWith({
        project,
      });
      final inRefs = stubOf(answer.refs!, project);
      final shift = answer.refs!.entries.length + 1;
      expect(inRefs.last, inRefs.first);
      final tokens = tokenSizeOf('${lines.join('\n')}\n');
      final header = reply.text
          .split('\n')
          .lastWhere((line) => line.contains('.refs.txt'));
      expect(
        header,
        startsWith(
          '==> bundle: ${docCountOf(answer.refs!.entries)} docs, $tokens '
          'tokens, ${lines.length} lines',
        ),
      );
      final refs = reply.json['refs']! as Map<String, Object?>;
      expect((refs['tokens'], refs['lines']), (tokens, lines.length));
      final listed = (refs['docs']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .singleWhere((d) => d['path'] == project);
      expect(listed['lines'], [inRefs.first + shift, inRefs.last + shift]);
      expect(
        lines[inRefs.first + shift - 1],
        stubLineOf(inRefs.name, inRefs.doc.docPath),
      );
      expect(
        lines
            .takeWhile((line) => line.startsWith('- '))
            .singleWhere((line) => line.contains(inRefs.name)),
        '- ${inRefs.name} · ${inRefs.first + shift}-'
        '${inRefs.last + shift}$mark',
      );
    });
  });
}
