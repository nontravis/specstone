import 'dart:convert';

import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/models/body_line.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/item_links.dart';
import 'package:specstone_core/src/index_query/models/cited_section.dart';
import 'package:specstone_core/src/index_query/models/classified_link.dart';
import 'package:specstone_core/src/index_query/models/line_facts.dart';
import 'package:specstone_core/src/index_query/models/line_range.dart';
import 'package:specstone_core/src/index_query/models/link_cite.dart';
import 'package:specstone_core/src/index_query/models/link_text.dart';
import 'package:test/test.dart';

/// The line facts of [text], as refresh computes them.
LineFacts _factsOf(String text) => parseIndexedDoc(
  docPath: 'doc.md',
  bytes: utf8.encode(text),
  match: const NoDocType(),
).content.lineFacts;

/// A link of [text] to [anchor] of other.md, placed on file line 8.
LinkText _link(String text, String? anchor) => LinkText(
  line: 8,
  column: 0,
  endLine: 8,
  endColumn: text.length + 4,
  text: text,
  target: 'other.md',
  anchor: anchor,
  shown: 'other.md#$anchor',
);

/// The link of [text] to [anchor] as written in [line], as the scan places
/// it.
LinkText _linkIn(String line, String text, String anchor) {
  final column = line.indexOf('[$text](');
  return LinkText(
    line: 8,
    column: column,
    endLine: 8,
    endColumn: line.indexOf(')', column) + 1,
    text: text,
    target: 'other.md',
    anchor: anchor,
    shown: 'other.md#$anchor',
  );
}

/// [cite] as a string a test compares by value.
String _show(LinkCite cite) => switch (cite) {
  DocCite() => 'doc',
  SectionCite(:final sectionKey) => 'section $sectionKey',
  ItemCite(:final sectionKey, :final itemId) => 'item $sectionKey $itemId',
  HeadingBlockCite(:final headingLine) => 'block $headingLine',
  UnresolvedCite() => 'unresolved',
};

/// [target] as a string a test compares by value.
String? _showTarget(AnchorTarget? target) => switch (target) {
  null => null,
  SectionTarget(:final sectionIndex) => 'section $sectionIndex',
  HeadingBlockTarget(:final headingLine) => 'block $headingLine',
  WholeDocTarget() => 'doc',
};

/// The body lines of [text], numbered from line 20, fence lines and the
/// lines between them fenced.
List<BodyLine> _body(String text) {
  var inFence = false;
  return [
    for (final (k, line) in text.split('\n').indexed)
      BodyLine(
        text: line,
        line: 20 + k,
        fenced: () {
          final isFence = line.trimLeft().startsWith('```');
          final fenced = inFence || isFence;
          if (isFence) inFence = !inFence;
          return fenced;
        }(),
      ),
  ];
}

/// The extent of [itemId] in [text] as `first-last`, or null.
String? _extent(
  String text,
  String itemId, {
  String? prefix,
  bool isAcceptanceCriteria = false,
}) {
  final extent = itemExtentsOf(
    _body(text),
    prefixId: prefix ?? itemId.replaceFirst(RegExp(r'\d+$'), ''),
    isAcceptanceCriteria: isAcceptanceCriteria,
  )[itemId];
  return extent == null ? null : '${extent.first}-${extent.last}';
}

void main() {
  group('classifyLink', () {
    const doc =
        '# T\n\n## Invariants\n\n- INV-1 one\n\n## Acceptance criteria\n\n'
        '### Scenario 6\n\nText.\n\n<a name="x"></a>\n';
    final facts = _factsOf('---\nx: 1\n---\n\n$doc');

    CitedSection? sectionAt(int index) => switch (index) {
      0 => const CitedSection(
        key: 'invariants',
        prefixId: 'INV-',
        isAcceptanceCriteria: false,
      ),
      1 => const CitedSection(
        key: 'acceptance_criteria',
        prefixId: null,
        isAcceptanceCriteria: true,
      ),
      _ => null,
    };

    String classify(
      String text,
      String? anchor, {
      LineFacts? on,
      CitedSection? Function(int)? at,
    }) {
      final target = anchor == null || anchor.isEmpty
          ? null
          : anchorTargetOf(on ?? facts, anchor);
      return _show(
        classifyLink(
          _link(text, anchor),
          target: target,
          sectionAt: at ?? sectionAt,
        ),
      );
    }

    test('a link whose whole text is an item ID of the '
        'section its anchor names is an item link', () {
      expect(classify('INV-9', 'invariants'), 'item invariants INV-9');
    });

    test('a link whose text is no item ID of that '
        'section is a section link', () {
      expect(classify('the rules', 'invariants'), 'section invariants');
    });

    test('a lettered form is no item ID', () {
      expect(classify('INV-9a', 'invariants'), 'section invariants');
    });

    test('S<N> on an acceptance_criteria section names '
        'its Scenario block, by number value', () {
      expect(
        classify('S06', 'acceptance-criteria'),
        'item acceptance_criteria Scenario 6',
      );
    });

    test('S<N> on any other section is no scenario', () {
      expect(classify('S6', 'invariants'), 'section invariants');
    });

    test('a doc link with no fragment or an empty one '
        'is a doc cite', () {
      expect(classify('text', null), 'doc');
      expect(classify('text', ''), 'doc');
    });

    test('a fragment naming a ### heading with no ID '
        'text is that heading block cite', () {
      expect(classify('the block', 'scenario-6'), 'block 13');
    });

    test('a ### anchor is a heading block even when the '
        'text reads as an item ID', () {
      expect(classify('INV-1', 'scenario-6'), 'block 13');
    });

    test('a fragment that matches no anchor of the '
        'target is unresolved, never a doc cite', () {
      expect(classify('INV-9', 'missing'), 'unresolved');
    });

    test(
      'an html id and the title cite the whole doc, as no fragment does',
      () {
        expect(classify('INV-9', 'x'), 'doc');
        expect(classify('INV-9', 't'), 'doc');
      },
    );

    test('a title slug the first section repeats cites the doc, and the '
        'section keeps its suffixed slug', () {
      final themes = _factsOf('# Themes\n\n## Themes\n\n- a\n');
      expect(classify('the doc', 'themes', on: themes), 'doc');
      expect(classify('the doc', 'themes-1', on: themes), 'section invariants');
    });

    test('a heading whose line the scan '
        'cannot pair cites the whole doc, and a missing one on that '
        'doc is still missing', () {
      final setext = _factsOf('# T\n\nSetext\n------\n\n## A\n');
      expect(classify('INV-1', 'a', on: setext), 'doc');
      expect(classify('INV-1', 'nope', on: setext), 'unresolved');
    });

    test('a section the caller holds none of cites the whole doc', () {
      expect(classify('INV-1', 'invariants', at: (_) => null), 'doc');
    });
  });

  group('anchorTargetOf', () {
    test('a ## anchor names its section', () {
      final facts = _factsOf('# T\n\n## Rules\n\n- RULE-1 one\n\n## More\n');
      expect(_showTarget(anchorTargetOf(facts, 'rules')), 'section 0');
      expect(_showTarget(anchorTargetOf(facts, 'more')), 'section 1');
    });

    test('a ### anchor names its heading block line', () {
      final facts = _factsOf(
        '# T\n\n## Acceptance criteria\n\n### Scenario 6\n\nText.\n',
      );
      expect(_showTarget(anchorTargetOf(facts, 'scenario-6')), 'block 5');
    });

    test('unknown heading lines give no '
        'section or block, never a guess', () {
      final facts = _factsOf('# T\n\n## A\n\nSetext\n---\n\n## B\n');
      expect(facts.headingLines, isNull);
      expect(_showTarget(anchorTargetOf(facts, 'a')), 'doc');
      expect(_showTarget(anchorTargetOf(facts, 'b')), 'doc');
      expect(anchorTargetOf(facts, 'c'), isNull);
    });

    test('an anchor the doc holds nowhere gives null', () {
      final facts = _factsOf('# T\n\n## Rules\n');
      expect(anchorTargetOf(facts, 'invariants'), isNull);
    });

    test('the title slug names the doc, the repeat of it its section', () {
      final facts = _factsOf('# Themes\n\n## Themes\n\n- a\n\n## More\n');
      expect(_showTarget(anchorTargetOf(facts, 'themes')), 'doc');
      expect(_showTarget(anchorTargetOf(facts, 'themes-1')), 'section 0');
    });

    test('an html id, which holds no line, names the doc', () {
      final facts = _factsOf('# T\n\n## Rules\n\n<a name="x"></a>\n');
      expect(facts.anchors!.holds('x'), isTrue);
      expect(_showTarget(anchorTargetOf(facts, 'x')), 'doc');
    });

    test('a heading below ### names the section that holds it', () {
      final facts = _factsOf(
        '# T\n\n## Rules\n\n### Block\n\n#### Deep\n\n## More\n',
      );
      expect(_showTarget(anchorTargetOf(facts, 'deep')), 'section 0');
    });
  });

  group('itemRangesOn', () {
    /// The ranges of [line], each link `(text, anchor)` of other.md cited as
    /// an item link of `rules` when its text starts `RULE-`, else a section
    /// link.
    List<String> rangesIn(String line, List<(String, String)> links) => [
      for (final r in itemRangesOn(line, [
        for (final (text, anchor) in links)
          ClassifiedLink(
            link: _linkIn(line, text, anchor),
            cite: text.startsWith('RULE-')
                ? ItemCite(sectionKey: anchor, itemId: text)
                : SectionCite(sectionKey: anchor),
          ),
      ]))
        '${r.first.cite.itemId}-${r.last.cite.itemId}',
    ];

    test('two item links to one section joined by '
        '" to " pair into one range', () {
      const line = '[RULE-14](other.md#rules) to [RULE-19](other.md#rules)';
      expect(rangesIn(line, [('RULE-14', 'rules'), ('RULE-19', 'rules')]), [
        'RULE-14-RULE-19',
      ]);
    });

    test('text other than " to " between '
        'the links gives no range', () {
      const line = '[RULE-14](other.md#rules) and [RULE-19](other.md#rules)';
      expect(
        rangesIn(line, [('RULE-14', 'rules'), ('RULE-19', 'rules')]),
        isEmpty,
      );
    });

    test('links of two sections never pair', () {
      const line = '[RULE-14](other.md#rules) to [RULE-2](other.md#invariants)';
      expect(
        rangesIn(line, [('RULE-14', 'rules'), ('RULE-2', 'invariants')]),
        isEmpty,
      );
    });

    test('a link alone gives no range', () {
      expect(
        rangesIn('[RULE-14](other.md#rules)', [('RULE-14', 'rules')]),
        isEmpty,
      );
    });

    test('a middle link ends one range and '
        'starts the next', () {
      const line =
          '[RULE-14](other.md#rules) to [RULE-16](other.md#rules) to '
          '[RULE-19](other.md#rules)';
      expect(
        rangesIn(line, [
          ('RULE-14', 'rules'),
          ('RULE-16', 'rules'),
          ('RULE-19', 'rules'),
        ]),
        ['RULE-14-RULE-16', 'RULE-16-RULE-19'],
      );
    });

    test('a section link with a digit in its '
        'text joins no range', () {
      const line = '[v2](other.md#rules) to [RULE-19](other.md#rules)';
      expect(rangesIn(line, [('v2', 'rules'), ('RULE-19', 'rules')]), isEmpty);
    });

    test('links on two lines never pair', () {
      const line = '[RULE-14](other.md#rules) to';
      const second = LinkText(
        line: 9,
        column: 0,
        endLine: 9,
        endColumn: 10,
        text: 'RULE-19',
        target: 'other.md',
        anchor: 'rules',
        shown: 'other.md#rules',
      );
      final ranges = itemRangesOn(line, [
        ClassifiedLink(
          link: _linkIn(line, 'RULE-14', 'rules'),
          cite: const ItemCite(sectionKey: 'rules', itemId: 'RULE-14'),
        ),
        const ClassifiedLink(
          link: second,
          cite: ItemCite(sectionKey: 'rules', itemId: 'RULE-19'),
        ),
      ]);
      expect(ranges, isEmpty);
    });
  });

  group('itemExtentsOf', () {
    test('an item spans its nested items', () {
      expect(
        _extent(
          '- RULE-1 one\n  - Enforcer\n  - Consistency\n- RULE-2 two\n',
          'RULE-1',
        ),
        '20-22',
      );
    });

    test('a bold ID, the form the docs use, is found '
        'with its nested items', () {
      expect(
        _extent(
          '- **INV-14** one\n  - Enforcer\n  - Consistency\n- **INV-15** two\n',
          'INV-14',
        ),
        '20-22',
      );
      expect(
        _extent('- **INV-14** one\n- **INV-15** two\n', 'INV-15'),
        '21-21',
      );
    });

    test('the ID is read as the index reads it, so a '
        'lettered or longer ID is another item', () {
      const text = '- RULE-1a lettered\n- RULE-12 twelve\n- RULE-1 one\n';
      expect(_extent(text, 'RULE-1'), '22-22');
      expect(_extent(text, 'RULE-12'), '21-21');
    });

    test('a nested ID item stops before its sibling '
        'nested items', () {
      const text = '- Group\n  - INV-1 a\n    - note\n  - INV-2 b\n- INV-3 c\n';
      expect(_extent(text, 'INV-1', prefix: 'INV-'), '21-22');
      expect(_extent(text, 'INV-2', prefix: 'INV-'), '23-23');
    });

    test('an indented fence that closes a list item '
        'stays in its extent, an unindented one does not', () {
      const text =
          '- RULE-1 x\n  ```dart\n  code\n  ```\n- RULE-2 y\n```\nz\n```\n';
      expect(_extent(text, 'RULE-1'), '20-23');
      expect(_extent(text, 'RULE-2'), '24-24');
    });

    test('a blank line before an indented fence keeps '
        'the code in the extent', () {
      const text = '- RULE-1 x\n\n  ```dart\n  code\n  ```\n\n- RULE-2 y\n';
      expect(_extent(text, 'RULE-1'), '20-24');
      expect(_extent(text, 'RULE-2'), '26-26');
    });

    test('blank lines before an unindented fence, or '
        'before the next item, stay out of the extent', () {
      const text = '- RULE-1 x\n\n```\nz\n```\n- RULE-2 y\n';
      expect(_extent(text, 'RULE-1'), '20-20');
    });

    test('an item an ID-headed ### heading starts spans '
        'its block up to the next heading of its level, blanks off', () {
      expect(
        _extent(
          '### NFR-P01 — Fast\n\n**Statement:** fast.\n\n'
              '### NFR-P02 — Cheap\n',
          'NFR-P01',
        ),
        '20-22',
      );
    });

    test('a bold ID heading is found, and a deeper '
        'heading does not end the block', () {
      expect(
        _extent(
          '### **NFR-P01** — Fast\n\n#### Notes\n\ntext\n\n### Other\n',
          'NFR-P01',
        ),
        '20-24',
      );
    });

    test('a quoted heading item ends at the next '
        'heading of its level', () {
      expect(
        _extent('> ### NFR-P01 — Fast\n>\n> text\n\n### Next\n', 'NFR-P01'),
        '20-22',
      );
    });

    test('a Scenario block spans its '
        'block, by number value, on an acceptance_criteria section', () {
      const text = '### Scenario 06\n\n- given\n\n### Scenario 7\n';
      expect(
        _extent(text, 'Scenario 6', prefix: null, isAcceptanceCriteria: true),
        '20-22',
      );
    });

    test('an ID the section holds no item of gives no '
        'extent', () {
      expect(_extent('- RULE-1 one\n', 'RULE-9'), isNull);
    });

    test('an item that carries no ID gives '
        'no extent', () {
      expect(_extent('- plain text\n', 'RULE-1'), isNull);
    });

    test('a repeated ID spans its first item', () {
      expect(
        _extent(
          '- RULE-1 one\n  - a\n- RULE-2 two\n- RULE-1 again\n',
          'RULE-1',
        ),
        '20-21',
      );
    });
  });

  group('itemExtentsOf keys', () {
    for (final (shape, text, prefix, ids) in [
      (
        'a repeated ID',
        '- RULE-1 one\n  - a\n- RULE-2 two\n- RULE-1 again\n',
        'RULE-',
        ['RULE-1', 'RULE-2'],
      ),
      (
        'nested ID items',
        '- Group\n  - INV-1 a\n    - note\n  - INV-2 b\n- INV-3 c\n',
        'INV-',
        ['INV-1', 'INV-2', 'INV-3'],
      ),
      (
        'an indented fence',
        '- RULE-1 x\n\n  ```dart\n  code\n  ```\n\n- RULE-2 y\n',
        'RULE-',
        ['RULE-1', 'RULE-2'],
      ),
      (
        'heading blocks',
        '### NFR-P01 — Fast\n\n#### Notes\n\ntext\n\n### NFR-P02 — Cheap\n',
        'NFR-P',
        ['NFR-P01', 'NFR-P02'],
      ),
    ]) {
      test('only an ID an item holds has an extent, with $shape', () {
        final extents = itemExtentsOf(
          _body(text),
          prefixId: prefix,
          isAcceptanceCriteria: false,
        );
        expect(extents.keys, unorderedEquals(ids));
      });
    }
  });

  group('headingBlockExtentOf', () {
    test('a ### heading with no ID spans its block up '
        'to the next heading of its level or above', () {
      final extent = headingBlockExtentOf(
        _body('### Notes\n\ntext\n\n#### Deeper\n\nmore\n\n### Next\n'),
        20,
      );
      expect(extent, const LineRange(first: 20, last: 26));
    });

    test('a heading inside fenced code ends nothing', () {
      final extent = headingBlockExtentOf(
        _body('### Notes\n```\n### no\n```\ntail\n'),
        20,
      );
      expect(extent, const LineRange(first: 20, last: 24));
    });

    // A heading item's block ends where the next heading item opens, so each
    // form ends it exactly when `opensHeadingItem` reads the line as one.
    const itemForms = <(String, bool)>[
      ('### Next', true),
      ('> ### Next', true),
      ('###', true),
      ('> ###', true),
      (' ### Next', false),
      ('###\tNext', false),
    ];
    const levelForms = <(String, bool)>[
      ('#### Deeper', false),
      ('## Above', true),
      ('> ## Above', true),
    ];
    for (final (next, endsBlock) in [...itemForms, ...levelForms]) {
      test('a ### heading item block ${endsBlock ? 'ends' : 'goes on'} '
          'at ${next.replaceAll('\t', r'\t')}', () {
        final extent = headingBlockExtentOf(
          _body('### Notes\n\ntext\n\n$next\n\nmore\n'),
          20,
        );
        expect(extent, LineRange(first: 20, last: endsBlock ? 22 : 26));
      });
    }

    test('a line that is no heading has no block', () {
      expect(headingBlockExtentOf(_body('text\n'), 20), isNull);
      expect(headingBlockExtentOf(_body('text\n'), 99), isNull);
    });
  });
}
