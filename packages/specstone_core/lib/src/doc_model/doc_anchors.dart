import 'package:markdown/markdown.dart';
import 'package:specstone_core/src/doc_model/doc.dart'
    show Doc, fenceScan, mayHoldFence;
import 'package:specstone_core/src/doc_model/html_attributes.dart';
import 'package:specstone_core/src/doc_model/markdown_body.dart';
import 'package:specstone_core/src/doc_model/markdown_lines.dart'
    show atxHeadingOf;
import 'package:specstone_core/src/doc_model/models/atx_heading.dart';
import 'package:specstone_core/src/doc_model/models/doc_anchors.dart';
import 'package:specstone_core/src/doc_model/text_scan.dart'
    show lfLinesOf, lineCountOf;

/// Returns the anchors of [body], the nodes `parseMarkdown` gave.
DocAnchors anchorsOf(List<Node> body) {
  final headings = <AtxHeading>[];
  final htmlIds = <String>{};
  _collect(body, headings: headings, htmlIds: htmlIds);
  return _anchorsFrom(headings, htmlIds);
}

DocAnchors _anchorsFrom(List<AtxHeading> headings, Set<String> htmlIds) =>
    DocAnchors(
      headingSlugs: _suffixed([
        for (final AtxHeading(:text) in headings) headingSlugOf(text),
      ]),
      headingLevels: [for (final AtxHeading(:level) in headings) level],
      htmlIds: htmlIds,
    );

/// Returns the anchors of the body text [body], or null when the anchor parse
/// fails.
DocAnchors? anchorsOfBody(String body) {
  final nodes = parseMarkdownTreeByBlock(body)?.nodes;
  return nodes == null ? null : anchorsOf(nodes);
}

/// Returns the anchor of the ATX heading that opens file line [line] of the doc
/// text [lfText], its repeat suffix included; null when none does, the line
/// sits in a fence, or a parse fails.
///
/// A doc whose heading lines and parsed headings do not pair reads the one
/// parsed heading of the line's level and slug; see [DocHeadings.anchorAt].
String? headingAnchorAt(String lfText, int line) =>
    DocHeadings.of(lfText)?.anchorAt(line);

/// Returns the anchor of the first `##` heading of the doc text [lfText]
/// whose slug is that of [header], its repeat suffix included; null when no
/// `##` heading has it.
String? sectionAnchorOf(String lfText, String header) =>
    DocHeadings.of(lfText)?.sectionAnchor(header);

/// Returns the file line of each ATX heading of [lines], the lines of a body
/// whose first line is file line `bodyStart + 1`, outside the lines [isFenced]
/// names, when each pairs with a heading `markdown` read in [anchors]: the same
/// level, and, for a heading text with no inline markup, the same slug; else
/// null.
///
/// A setext heading or a heading inside a quote or a list is a heading to
/// `markdown` and no line here, and a `##` line inside an HTML block is a
/// line here and no heading to `markdown`, so a doc where the two disagree
/// keeps no line.
List<int>? headingLinesOf(
  List<String> lines,
  int bodyStart,
  DocAnchors anchors, {
  required bool Function(int line) isFenced,
}) {
  final levels = anchors.headingLevels;
  final found = <int>[];
  final foundLevels = <int>[];
  final texts = <String>[];
  for (final (i, text) in lines.indexed) {
    final line = bodyStart + i + 1;
    if (text.isEmpty ||
        (text.codeUnitAt(0) != _hash && text.codeUnitAt(0) != _space)) {
      continue;
    }
    if (isFenced(line)) continue;
    final heading = atxHeadingOf(text);
    if (heading == null) continue;
    found.add(line);
    foundLevels.add(heading.level);
    texts.add(heading.text);
  }
  if (found.length != levels.length) return null;
  for (var i = 0; i < levels.length; i++) {
    if (foundLevels[i] != levels[i]) return null;
    if (!_sameSlug(anchors.headingSlugs[i], texts[i], levels[i])) return null;
  }
  return found;
}

const _space = 0x20;
const _hash = 0x23;

/// The characters that start inline markup, which make a heading's slug
/// differ from the slug of its written text.
final _inlineMarkup = RegExp(r'[`*_\[<&\\!~]');

/// Whether [parsed], a slug `markdown` gave a heading, is the slug of the
/// heading of [level] written as [text], bar a `-1`, `-2` repeat suffix.
///
/// A text with inline markup is parsed as a heading alone, for the slug the
/// parser gives it.
bool _sameSlug(String parsed, String text, int level) {
  final slug = _inlineMarkup.hasMatch(text)
      ? anchorsOfBody('${'#' * level} $text')?.headingSlugs.firstOrNull
      : headingSlugOf(text);
  if (slug == null) return false;
  if (parsed == slug) return true;
  return parsed.startsWith('$slug-') &&
      int.tryParse(parsed.substring(slug.length + 1)) != null;
}

/// One doc text's headings, read once: the parsed ones, their anchors, and,
/// when the doc's ATX lines pair with them, the file line of each.
final class DocHeadings {
  const new _(
    this._headings,
    this._anchors,
    this._lines,
    this._bodyStart,
    this._fenced,
    this._paired,
  );

  /// Reads the headings of [lfText]; null when its markdown parse fails.
  static DocHeadings? of(String lfText) {
    final body = Doc.parse(lfText).afterFrontmatter;
    final nodes = parseMarkdownTreeByBlock(body)?.nodes;
    if (nodes == null) return null;
    final headings = <AtxHeading>[];
    final htmlIds = <String>{};
    _collect(nodes, headings: headings, htmlIds: htmlIds);
    final anchors = _anchorsFrom(headings, htmlIds);
    final lines = lfLinesOf(body);
    final fenced = mayHoldFence(body)
        ? fenceScan(lines).fenced
        : const <bool>[];
    final bodyStart = lineCountOf(
      lfText.substring(0, lfText.length - body.length),
    );
    bool isFenced(int line) {
      final i = line - bodyStart - 1;
      return i >= 0 && i < fenced.length && fenced[i];
    }

    return DocHeadings._(
      headings,
      anchors,
      lines,
      bodyStart,
      isFenced,
      headingLinesOf(lines, bodyStart, anchors, isFenced: isFenced),
    );
  }

  final List<AtxHeading> _headings;
  final DocAnchors _anchors;
  final List<String> _lines;
  final int _bodyStart;
  final bool Function(int line) _fenced;

  // The file line of each parsed heading; null when the two do not pair.
  final List<int>? _paired;

  /// Returns the anchor of the ATX heading that opens file line [line], its
  /// repeat suffix included; null when none does or the line sits in a fence.
  ///
  /// When the doc's ATX lines and parsed headings do not pair, the anchor is
  /// that of the one parsed heading of the line's level and slug; null when
  /// none or several match.
  String? anchorAt(int line) {
    final paired = _paired;
    if (paired != null) {
      final at = paired.indexOf(line);
      return at < 0 ? null : _anchors.headingSlugs[at];
    }
    final at = line - _bodyStart - 1;
    if (at < 0 || at >= _lines.length || _fenced(line)) return null;
    final heading = atxHeadingOf(_lines[at]);
    if (heading == null) return null;
    final matches = [
      for (final (i, slug) in _anchors.headingSlugs.indexed)
        if (_anchors.headingLevels[i] == heading.level &&
            _sameSlug(slug, heading.text, heading.level))
          slug,
    ];
    return matches.length == 1 ? matches.single : null;
  }

  /// Returns the anchor of the first `##` heading whose slug is that of
  /// [header], its repeat suffix included; null when no `##` heading has it.
  ///
  /// A `###` or a title of the same text never stands in for the section.
  String? sectionAnchor(String header) {
    final slug = headingSlugOf(header);
    for (final (at, heading) in _headings.indexed) {
      if (heading.level == 2 && headingSlugOf(heading.text) == slug) {
        return _anchors.headingSlugs[at];
      }
    }
    return null;
  }
}

/// Returns the GitHub slug of a heading's rendered text, before any suffix.
///
/// Follows github-slugger: lower-case the text, remove every
/// character outside `\p{Alphabetic}`, `\p{M}`, `\p{Nd}`, `\p{Pc}`, space, and
/// `-`, then turn each space into `-`.
///
/// A word-final `Σ` lower-cases to `ς`, the one context rule V8's lower-case
/// applies and Dart's does not.
String headingSlugOf(String renderedText) => renderedText
    .replaceAll(_finalCapitalSigma, _finalSmallSigma)
    .toLowerCase()
    .replaceAll(_nonSlugCharacter, '')
    .replaceAll(' ', '-');

/// Unicode's Final_Sigma context: a cased letter before, then any
/// case-ignorable characters, and no cased letter after them.
final _finalCapitalSigma = RegExp(
  r'(?<=\p{Cased}\p{Case_Ignorable}*)Σ(?!\p{Case_Ignorable}*\p{Cased})',
  unicode: true,
);
const _finalSmallSigma = 'ς';

// The characters github-slugger's generated regex removes: everything its
// keep class (`\p{Alphabetic}`, `\p{M}`, `\p{Nd}`, `\p{Pc}`) does not hold,
// bar space and `-`, which stay.
final _nonSlugCharacter = RegExp(
  r'[^\p{Alphabetic}\p{M}\p{Nd}\p{Pc} -]',
  unicode: true,
);

/// Returns [slugs] with each repeat suffixed `-1`, `-2`, and so on, by that
/// base slug's count of repeats so far, tried again until free.
List<String> _suffixed(List<String> slugs) {
  final taken = <String>{};
  final counts = <String, int>{};
  return [
    for (final slug in slugs) _freeSlug(slug, taken: taken, counts: counts),
  ];
}

String _freeSlug(
  String slug, {
  required Set<String> taken,
  required Map<String, int> counts,
}) {
  var result = slug;
  while (taken.contains(result)) {
    final count = (counts[slug] ?? 0) + 1;
    counts[slug] = count;
    result = '$slug-$count';
  }
  taken.add(result);
  return result;
}

// Walks [nodes] once: each h1-h6 element's text gives a heading, and each
// Text node outside `code` and `pre` holds raw html whose start tags may
// carry an id or an a's name. Footnote elements carry their ids as element
// attributes, never as raw text, so they stay out.
void _collect(
  List<Node> nodes, {
  required List<AtxHeading> headings,
  required Set<String> htmlIds,
}) {
  for (final node in nodes) {
    if (node is! Element) {
      final text = node is Text ? node.text : '';
      if (text.isNotEmpty) _collectHtmlIds(text, htmlIds);
      continue;
    }
    if (node.tag == 'code' || node.tag == 'pre') continue;
    if (_isHeading(node.tag)) {
      headings.add(
        AtxHeading(
          level: node.tag.codeUnitAt(1) - 0x30,
          text: _renderedText(node),
        ),
      );
    }
    final children = node.children;
    if (children != null) {
      _collect(children, headings: headings, htmlIds: htmlIds);
    }
  }
}

// A heading's rendered text: the text nodes under it, raw tags dropped and
// html entities decoded, as the renderer would emit them.
String _renderedText(Element heading) =>
    _decodeEntities(_stripTags(_rawText(heading.children)));

String _rawText(List<Node>? nodes) {
  if (nodes == null) return '';
  final parts = <String>[];
  for (final node in nodes) {
    if (node is Text) {
      parts.add(node.text);
    } else if (node is Element) {
      parts.add(_rawText(node.children));
    }
  }
  return parts.join();
}

// Drops raw tags from heading text: markdown keeps them inside Text nodes.
// A quoted attribute value may hold `>`, so quotes are skipped, as the
// scanner in html_attributes.dart reads them.
String _stripTags(String text) {
  final out = StringBuffer();
  var i = 0;
  while (i < text.length) {
    final open = text.indexOf('<', i);
    if (open < 0) {
      out.write(text.substring(i));
      break;
    }
    out.write(text.substring(i, open));
    var end = open + 1;
    var quoted = 0;
    while (end < text.length) {
      final unit = text.codeUnitAt(end);
      if (quoted != 0) {
        if (unit == quoted) quoted = 0;
      } else if (unit == 0x22 || unit == 0x27) {
        quoted = unit;
      } else if (unit == 0x3E) {
        break;
      }
      end += 1;
    }
    i = end < text.length ? end + 1 : text.length;
  }
  return out.toString();
}

final _entity = RegExp(
  '&(?:[a-zA-Z][a-zA-Z0-9]*|#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6});',
);

// Decodes the entity references the markdown package decodes: named, decimal,
// and hex. Mirrors markdown 7.3.1's `decodeHtmlCharacters`, which is not
// exported.
String _decodeEntities(String text) => text.replaceAllMapped(_entity, _decode);

String _decode(Match match) {
  final body = match[0]!;
  final name = body.substring(1, body.length - 1);
  if (name.startsWith('#')) {
    final hex = name.startsWith('#x') || name.startsWith('#X');
    final digits = hex ? name.substring(2) : name.substring(1);
    final value = int.tryParse(digits, radix: hex ? 16 : 10);
    if (value == null || value == 0 || value > 0x10FFFF) {
      return String.fromCharCode(0xFFFD);
    }
    return String.fromCharCode(value);
  }
  return _namedEntities[name] ?? body;
}

// The named entities markdown 7.3.1 decodes; only those with slug-relevant
// characters matter, so the rest stay as written, as github-slugger would
// receive them from the rendered html anyway.
const _namedEntities = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
};

bool _isHeading(String tag) =>
    tag.length == 2 &&
    tag.codeUnitAt(0) == 0x68 /* h */ &&
    tag.codeUnitAt(1) >= 0x31 &&
    tag.codeUnitAt(1) <= 0x36;

void _collectHtmlIds(String rawHtml, Set<String> htmlIds) {
  // A start tag needs a `<`; text without one holds none.
  if (!rawHtml.contains('<')) return;
  final filtered = withTagFilter(rawHtml.replaceAll(_rawTextElement, ''));
  for (final attribute in scanStartTagAttributes(filtered)) {
    if (attribute.name == 'id' ||
        (attribute.tag == 'a' && attribute.name == 'name')) {
      htmlIds.add(attribute.value);
    }
  }
}

// The html raw-text elements: their content is text, never markup, so a tag
// written inside one (the filter escapes its start tag) holds no id.
final _rawTextElement = RegExp(
  r'<(script|style|textarea|title|xmp|plaintext)\b[^>]*>[\s\S]*?'
  r'(?:</\1\s*>|$)',
  caseSensitive: false,
);
