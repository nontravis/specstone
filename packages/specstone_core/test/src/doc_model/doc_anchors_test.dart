import 'dart:convert';
import 'dart:io';

import 'package:markdown/markdown.dart';
import 'package:specstone_core/src/doc_model/doc_anchors.dart';
import 'package:specstone_core/src/doc_model/markdown_body.dart';
import 'package:test/test.dart';

import '../../helpers/package_root.dart';

void main() {
  group('github-slugger fixture, one doc in order', () {
    final entries = _fixtureEntries();
    final anchors = anchorsOf([
      for (final entry in entries)
        if (!_skipped.containsKey(entry.name))
          Element('h2', [Text(entry.input)]),
    ]);
    var slugIndex = 0;
    for (final entry in entries) {
      if (_skipped.containsKey(entry.name)) {
        test(
          '${entry.name} (skipped, see README)',
          skip: _skipped[entry.name],
          () {},
        );
        continue;
      }
      final expected = entry.expected;
      final i = slugIndex++;
      test(entry.name, () {
        expect(anchors.headingSlugs[i], expected);
      });
    }
  });

  group('heading slugs', () {
    test('### `move` — FR-01 gives move--fr-01', () {
      final anchors = anchorsOf(_parse('### `move` — FR-01\n'));
      expect(anchors.headingSlugs, ['move--fr-01']);
      expect(anchorsOf(_parse('## A & B\n')).headingSlugs, ['a--b']);
    });

    test('a heading with a link, emphasis, and raw span gives text only', () {
      final anchors = anchorsOf(
        _parse('## [a link](x.md) and *stress* <span>raw</span>\n'),
      );
      expect(anchors.headingSlugs, ['a-link-and-stress-raw']);
    });

    test('a quoted > inside a raw tag is not the tag end', () {
      final anchors = anchorsOf(_parse('## <span title="a>b">x</span>\n'));
      expect(anchors.headingSlugs, ['x']);
    });

    test('Notes, Notes, Notes-1 gives notes, notes-1, notes-1-1', () {
      final anchors = anchorsOf(_parse('## Notes\n\n## Notes\n\n## Notes-1\n'));
      expect(anchors.headingSlugs, ['notes', 'notes-1', 'notes-1-1']);
    });

    test('a Thai heading keeps every vowel and tone mark', () {
      final anchors = anchorsOf(_parse('## ภาษาไทย ทดสอบ\n'));
      expect(anchors.headingSlugs, ['ภาษาไทย-ทดสอบ']);
    });

    test('a word-final capital sigma lower-cases to final sigma, as '
        'V8 does; any other stays medial', () {
      expect(headingSlugOf('ΟΔΟΣ ΟΔΟΣ'), 'οδος-οδος');
      expect(headingSlugOf('ΑΣ. ΑΣ1'), 'ας-ας1');
      expect(headingSlugOf('ΣΟΦΙΑ Σ'), 'σοφια-σ');
      expect(headingSlugOf("ΑΣ'Β"), 'ασβ');
    });

    test('Q&A: 50%! gives qa-50', () {
      final anchors = anchorsOf(_parse('## Q&A: 50%!\n'));
      expect(anchors.headingSlugs, ['qa-50']);
    });

    test(
      'the title line counts: # Notes then ## Notes gives notes, notes-1',
      () {
        final anchors = anchorsOf(_parse('# Notes\n\n## Notes\n'));
        expect(anchors.headingSlugs, ['notes', 'notes-1']);
      },
    );
  });

  group('html ids', () {
    test('<a id>, <span id>, <a name> all count', () {
      final anchors = anchorsOf(
        _parse(
          '<a id="my-id"></a>\n<span id="my-id"></span>\n'
          '<a name="my-id">x</a>\n',
        ),
      );
      expect(anchors.htmlIds, contains('my-id'));
      expect(anchors.holds('my-id'), isTrue);
    });

    test('A, A-1, A headings and a body id a', () {
      final anchors = anchorsOf(
        _parse('<p id="A">x</p>\n\n## A\n\n## A\n\n## A-1\n\n## A\n'),
      );
      expect(anchors.holds('a'), isTrue);
      expect(anchors.holds('a-1'), isTrue);
      expect(anchors.holds('a-2'), isTrue);
    });

    test('a footnote id stays out of the set', () {
      final anchors = anchorsOf(_parse('a footnote[^1]\n\n[^1]: note\n'));
      expect(anchors.htmlIds.contains('fn-1'), isFalse);
      expect(anchors.htmlIds.contains('fnref-1'), isFalse);
      expect(anchors.holds('fn-1'), isFalse);
    });

    test('an id inside a script tag the filter escapes does not count', () {
      final anchors = anchorsOf(
        _parse(
          '<script type="text/javascript" id="on-script">var x = '
          '"<span id=\'in-script\'>";</script>\n',
        ),
      );
      expect(anchors.htmlIds.contains('in-script'), isFalse);
      expect(anchors.htmlIds.contains('on-script'), isFalse);
    });

    test('an id inside an html comment does not count', () {
      final anchors = anchorsOf(_parse('<!-- <span id="in-comment"> -->\n'));
      expect(anchors.htmlIds.contains('in-comment'), isFalse);
    });

    test('an id inside inline code does not count', () {
      final anchors = anchorsOf(_parse('`<span id="in-code">`\n'));
      expect(anchors.htmlIds.contains('in-code'), isFalse);
    });

    test('an id inside a fenced block does not count', () {
      final anchors = anchorsOf(_parse('```\n<span id="in-fence">\n```\n'));
      expect(anchors.htmlIds.contains('in-fence'), isFalse);
    });
  });

  group('heading anchors of a doc text', () {
    const doc =
        '---\nk: v\n---\n# T\n\n## Data\n\n### Same\n\n## Same\n\n'
        '```md\n## Same\n```\n\ntext\n';

    test(
      "headingAnchorAt gives the heading's anchor at a line, a repeat suffix "
      'included, and null off a heading or in a fence',
      () {
        expect(headingAnchorAt(doc, 4), 't');
        expect(headingAnchorAt(doc, 6), 'data');
        expect(headingAnchorAt(doc, 8), 'same');
        expect(headingAnchorAt(doc, 10), 'same-1');
        expect(headingAnchorAt(doc, 13), isNull);
        expect(headingAnchorAt(doc, 17), isNull);
        expect(headingAnchorAt(doc, 99), isNull);
      },
    );

    test(
      'sectionAnchorOf gives the anchor of the first ## heading of a header, '
      'a repeat suffix included, and null when the doc lacks it',
      () {
        expect(sectionAnchorOf(doc, 'Same'), 'same-1');
        expect(sectionAnchorOf(doc, 'Data'), 'data');
        expect(sectionAnchorOf(doc, 'Absent'), isNull);
        expect(sectionAnchorOf('# T\n\n### Only\n', 'Only'), isNull);
      },
    );
  });

  group('heading anchors of a doc whose heading lines do not pair', () {
    // The setext title is a heading to markdown and no ATX line.
    const doc = 'Title\n=====\n\n## Data\n\n### Same\n\n## Same\n';

    // ignore: lines_longer_than_80_chars // one literal so check finds it
    test('sectionAnchorOf gives the anchor of a ## heading from the parsed headings', () {
      expect(sectionAnchorOf(doc, 'Data'), 'data');
      expect(sectionAnchorOf(doc, 'Same'), 'same-1');
    });

    // ignore: lines_longer_than_80_chars // one literal so check finds it
    test("headingAnchorAt takes the parsed heading of the line's level and slug when exactly one matches, else null", () {
      expect(headingAnchorAt(doc, 4), 'data');
      expect(headingAnchorAt(doc, 8), 'same-1');
      expect(headingAnchorAt(doc, 6), 'same');
      expect(
        headingAnchorAt('Title\n=====\n\n## Same\n\n## Same\n', 4),
        isNull,
      );
    });
  });

  group('anchorsOfBody (scoped parse)', () {
    // Each body has no link syntax, so it takes the scoped parse; its anchors
    // must equal the full parse's.
    void pinsToFullParse(String name, String body) {
      test(name, () {
        final full = anchorsOf(_parse(body));
        final scoped = anchorsOfBody(body);
        expect(scoped, isNotNull);
        expect(scoped!.toJson(), full.toJson());
      });
    }

    pinsToFullParse(
      'a heading with inline markup, an html id, an <a name>, and a heading '
          'equal to the title',
      '# Title\n\n## `code` and *stress*\n\n'
          '<span id="raw-id">x</span>\n\n<a name="named">y</a>\n\n'
          'plain prose with no link syntax\n\n## Title\n',
    );

    pinsToFullParse(
      'an entity-escaped id never becomes a literal tag',
      'prose with &lt;a id="escaped"&gt; in it\n\n## Real\n',
    );

    pinsToFullParse(
      'a heading inside a blockquote and a setext heading',
      '> ## Quoted\n\ntext\nsetext\n=====\n',
    );
  });
}

// Entries skipped because a code point's casing or Unicode category changed
// between github-slugger's tables (V8's) and Dart's; reasons in the README.
const _skipped = <String, String>{
  'Cased_Letter': 'Dart toLowerCase leaves U+01C5-class capitals uncased',
  'Letter': 'Dart toLowerCase leaves U+A640-class capitals uncased',
  'Uppercase_Letter':
      'Dart toLowerCase leaves U+0524 and Cherokee capitals '
      'uncased, and maps U+0130 to i, not i + U+0307',
  'Unassigned':
      'U+3174F is Lo in Dart Unicode tables and unassigned in '
      "github-slugger's",
};

typedef _FixtureEntry = ({String name, String input, String expected});

List<_FixtureEntry> _fixtureEntries() {
  final file = File.fromUri(
    packageRoot().uri.resolve('test/fixtures/github_slugger/fixtures.json'),
  );
  final entries = jsonDecode(file.readAsStringSync()) as List<Object?>;
  return [
    for (final entry in entries)
      switch (entry) {
        {
          'name': final String name,
          'input': final String input,
          'expected': final String expected,
        } =>
          (name: name, input: input, expected: expected),
        _ => throw FormatException('not a fixture entry: $entry'),
      },
  ];
}

List<Node> _parse(String text) {
  final nodes = parseMarkdown(text);
  if (nodes == null) throw StateError('parseMarkdown failed: $text');
  return nodes;
}
