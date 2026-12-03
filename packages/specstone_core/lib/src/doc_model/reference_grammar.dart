import 'package:markdown/markdown.dart' show Document, Element, ExtensionSet;
import 'package:specstone_core/src/doc_model/doc_items.dart'
    show headingItemTextOf;
import 'package:specstone_core/src/doc_model/models/base_suffix.dart';
import 'package:specstone_core/src/doc_model/models/destination_kind.dart';
import 'package:specstone_core/src/doc_model/models/destination_parts.dart';
import 'package:specstone_core/src/doc_model/models/doc_address.dart';
import 'package:specstone_core/src/doc_model/models/id_read.dart';
import 'package:specstone_core/src/doc_model/models/item_id_at.dart';
import 'package:specstone_core/src/doc_model/percent_decode.dart';

/// The one-code-point letter test: a letter ends no ID.
final _letters = RegExp(r'\p{L}', unicode: true);

bool _isDigit(int code) => code >= 0x30 && code <= 0x39;

// The index of the first digit of [text]; -1 when it holds none.
int _firstDigitAt(String text) {
  for (var at = 0; at < text.length; at++) {
    if (_isDigit(text.codeUnitAt(at))) return at;
  }
  return -1;
}

final _docTypeId = RegExp(r'^[a-z][a-z0-9_]*$');

/// Whether all of [text] is shaped like a doc type id: `[a-z][a-z0-9_]*`.
bool isDocTypeIdShaped(String text) => _docTypeId.hasMatch(text);

final _targetWithList = RegExp(r'([a-z][a-z0-9_]*:[^\s#()]+)\s*\(([^)]*)\)');

/// A section key as a whole list item or address tail.
final _sectionKey = RegExp(r'^[A-Za-z0-9_]+$');

/// One section a text names: the doc address as written, and a section key.
final class NamedSection {
  const new(this.docAddress, this.key);

  /// A `<type>:<name>` or a DocPath.
  final String docAddress;

  /// The key after `#`, or one item of a `(<list>)`.
  final String key;
}

/// Returns each section [text] names, in the order of its three forms: a
/// `<type>:<name>#<key>` address, a `<DocPath>#<key>` address, and each key of
/// a `<type>:<name> (<list>)` target; a list item that is no key is skipped
/// (see [holdsUnreadSectionToken]).
Iterable<NamedSection> sectionsNamedIn(String text) sync* {
  for (final match in _sectionAddress.allMatches(text)) {
    yield NamedSection(match[1]!, match[2]!);
  }
  for (final match in _docPathSectionAddress.allMatches(text)) {
    yield NamedSection(match[1]!, match[2]!);
  }
  for (final match in _targetWithList.allMatches(text)) {
    for (final item in match[2]!.split(',')) {
      final key = item.replaceAll('#', '').trim();
      if (_sectionKey.hasMatch(key)) yield NamedSection(match[1]!, key);
    }
  }
}

/// A `#` with a non-blank character on each side.
final _joinedHash = RegExp(r'\S#\S');

/// Whether [text] holds a `#`-joined token, or a list item, that none of the
/// three forms [sectionsNamedIn] reads took whole, such as `x.md#missing-key`,
/// `FR:b#missing`, or a list item `mis-sing`.
///
/// A line that holds one names a section the grammar cannot check, so a caller
/// that lands on a section keeps it open.
bool holdsUnreadSectionToken(String text) {
  var rest = text;
  for (final match in _targetWithList.allMatches(text)) {
    final items = match[2]!.split(',');
    for (final item in items) {
      final key = item.replaceAll('#', '').trim();
      if (key.isNotEmpty && !_sectionKey.hasMatch(key)) return true;
    }
    rest = rest.replaceFirst(match[0]!, ' ');
  }
  for (final read in [_sectionAddress, _docPathSectionAddress]) {
    rest = rest.replaceAll(read, ' ');
  }
  return _joinedHash.hasMatch(rest);
}

final _cleanNameBody = RegExp(r'^[^\s`@#,;)\]:.]+$');

/// Whether all of [body] is a Name body: no blank, backtick, `@`, `#`, `,`,
/// `;`, `)`, `]`, `:`, or `.`, and at least one character.
bool isCleanNameBody(String body) => _cleanNameBody.hasMatch(body);

/// The Names table's bounds of a name: one of these before it, and one after.
const _nameLeftBound = r'[ \t`(\[]';
const _nameRightBound = r'[ \t`@#:,.;)\]]';

/// The bound after a section key: a name's right bound but `#`, since a key a
/// second `#` follows names more than the section (`<key>#<item>`).
const _sectionKeyRightBound = r'[ \t`@:,.;)\]]';

const _docPathBody = '[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*';

final _docPathText = RegExp('^$_docPathBody\$');

/// Whether all of [text] is a DocPath: `/`-joined segments of
/// `[A-Za-z0-9_.-]`, none empty, ending in `.md`.
bool isDocPathText(String text) =>
    text.endsWith('.md') && _docPathText.hasMatch(text);

/// Returns a multi-line search for any of [forms], each escaped, that holds
/// only where the Names table bounds it.
///
/// An [isLeadless] search is for an item that leads with no doc name: `*` and
/// `,` also bound a form on its left, and `*` on its right.
RegExp mentionSearchOf(Iterable<String> forms, {bool isLeadless = false}) {
  final left = isLeadless ? r'[ \t`(\[*,]' : _nameLeftBound;
  final right = isLeadless ? r'[ \t`@#:,.;)\]*]' : _nameRightBound;
  return RegExp(
    '(?<=^|$left)(?:${forms.map(RegExp.escape).join('|')})(?=\$|$right)',
    multiLine: true,
  );
}

const _docPathSuffix = '.md';

/// Returns [token] up to its first `.md` that ends it or is followed by `:` or
/// `.`, else null.
String? docPathPrefixOf(String token) {
  final end = token.indexOf(_docPathSuffix) + _docPathSuffix.length;
  if (end < _docPathSuffix.length) return null;
  final rest = token.substring(end);
  return rest.isEmpty || rest[0] == ':' || rest[0] == '.'
      ? token.substring(0, end)
      : null;
}

final _leadEnd = RegExp(' — |: ');

/// Returns [itemText] up to its first ` — ` or `: `, else all of it.
String leadTextOf(String itemText) {
  final end = itemText.indexOf(_leadEnd);
  return end < 0 ? itemText : itemText.substring(0, end);
}

/// The fault message for an `id` that is not [isDocTypeIdShaped].
const slugIdMessage = 'the key id must be a slug: [a-z][a-z0-9_]*';

/// Reads [text] as a doc address: an optional `<doc type>:` prefix, a Name
/// or path, and an optional `#<section key>`.
///
/// The text before the first `:` is a prefix only when it is one slug; any
/// other text reads whole as the body.
DocAddress readDocAddress(String text) {
  final hash = text.indexOf('#');
  final beforeHash = hash < 0 ? text : text.substring(0, hash);
  final sectionKey = hash < 0 ? null : text.substring(hash + 1);
  final colon = beforeHash.indexOf(':');
  if (colon <= 0 || !isDocTypeIdShaped(beforeHash.substring(0, colon))) {
    return DocAddress(body: beforeHash, sectionKey: sectionKey);
  }
  return DocAddress(
    typeId: beforeHash.substring(0, colon),
    body: beforeHash.substring(colon + 1),
    sectionKey: sectionKey,
  );
}

/// Whether [key] after a `#` names an item ID, not a section key: it starts
/// with an upper-case ASCII letter, and a section key is a lower-case slug or
/// `_lead`.
bool isItemKey(String key) {
  if (key.isEmpty) return false;
  final first = key.codeUnitAt(0);
  return first >= 0x41 && first <= 0x5A;
}

final _baseSuffix = RegExp(r'^(.*)@([0-9a-f]{12})$', dotAll: true);

/// Returns [text] split at a trailing `@<hash>` of 12 lowercase hex
/// characters, or null when it ends in none.
BaseSuffix? readBaseSuffix(String text) {
  final match = _baseSuffix.firstMatch(text);
  return match == null ? null : BaseSuffix(rest: match[1]!, hash: match[2]!);
}

/// Whether [name], or [name] less its `#<key>`, is [path] or its doc part.
bool namesDocPath(String name, String path) {
  final keyAt = name.lastIndexOf('#');
  return [
    name,
    if (keyAt >= 0) name.substring(0, keyAt),
  ].any((doc) => path == doc || path.startsWith('$doc#'));
}

/// A `<type>:<name>`, `#`, and a section key that ends where
/// [_sectionKeyRightBound] bounds it.
final _sectionAddress = RegExp(
  '([a-z][a-z0-9_]*:[^\\s#,`)]+)#([A-Za-z0-9_]+)(?=\$|$_sectionKeyRightBound)',
  multiLine: true,
);

/// A DocPath, `#`, and a section key, bounded on the left as the Names table
/// bounds a name and on the right by [_sectionKeyRightBound].
final _docPathSectionAddress = RegExp(
  '(?<=^|$_nameLeftBound)($_docPathBody\\.md)#([A-Za-z0-9_]+)'
  '(?=\$|$_sectionKeyRightBound)',
  multiLine: true,
);

/// A run of the characters a Name or a doc type prefix is written in.
final _addressRun = RegExp('[a-z0-9_/:]+');

/// The `/` and `:` that open or close a run.
final _runEdge = RegExp(r'^[/:]+|[/:]+$');

/// A no-lookup address found in a line of text.
final class AddressToken {
  const new({required this.column, required this.text, required this.address});

  /// The 0-based offset of the first character of [text] in its line.
  final int column;
  final String text;
  final DocAddress address;
}

/// Returns the no-lookup addresses [text] holds, each a run of slug
/// characters, `/`, and `:` that any other text bounds, less the `/` and `:`
/// that open or close it, in order.
List<AddressToken> addressTokensIn(String text) => [
  for (final run in _addressRun.allMatches(text)) ?_tokenOf(run),
];

AddressToken? _tokenOf(Match run) {
  final written = run[0]!;
  final text = written.replaceAll(_runEdge, '');
  final address = readDocAddress(text);
  if (!address.isReferenceWithoutLookup) return null;
  return AddressToken(
    column: run.start + written.indexOf(text),
    text: text,
    address: address,
  );
}

/// A web address: a scheme, `://`, and the text to the next whitespace,
/// bracket, quote, `|`, or `<`.
final _webAddress = RegExp(
  '(?<![A-Za-z0-9.])[A-Za-z][A-Za-z0-9+\\-]*://[^\\s\\])"\'|<]*',
);

/// A Mermaid node-shape delimiter that holds a slash or a backslash.
final _nodeShape = RegExp(r'\[[/\\]|[/\\]\]');

/// A run that starts with `/` or follows a `.` after a letter or digit: part
/// of a path or a host.
final _pathRun = RegExp(
  r'(?<![a-z0-9_/:])/[a-z0-9_/:]*|(?<=[A-Za-z0-9]\.)[a-z0-9_/:]+',
);

/// A sequence-diagram message up to the `:` that opens its text: sender,
/// arrow, receiver; the first on its line, after any container marks.
final _sequenceMessage = RegExp(
  r'\w+\s*(?:<<-->>|<<->>|-->>|--\)|--x|->>|-\)|-x|-->|->)[+-]?\s*\w+\s*:',
);

String _blanked(Match match) => ' ' * match[0]!.length;

/// Returns the no-lookup tokens of [line], a line of a `mermaid` block: those
/// of [addressTokensIn], less any in a web address or a path, the shape marks
/// around a node's text, and, when [isSequence], the sender, arrow, and
/// receiver of a message, whose `:` is no type prefix.
List<AddressToken> mermaidTokensIn(String line, {bool isSequence = false}) {
  final message = isSequence
      ? line.replaceFirstMapped(_sequenceMessage, _blanked)
      : line;
  return addressTokensIn(
    message
        .replaceAllMapped(_webAddress, _blanked)
        .replaceAllMapped(_nodeShape, _blanked)
        .replaceAllMapped(_pathRun, _blanked),
  );
}

/// Returns the no-lookup addresses [text] holds, in order.
List<DocAddress> referencesWithoutLookupIn(String text) => [
  for (final token in addressTokensIn(text)) token.address,
];

const _asciiLimit = 0x80;
const _colonUnit = 0x3A;
const _commaUnit = 0x2C;
const _dotUnit = 0x2E;
const _semicolonUnit = 0x3B;
const _zeroUnit = 0x30;
const _nineUnit = 0x39;

/// Returns [path], a doc path written in prose, less the sentence mark and
/// the line suffix (`:12`, `:12:5`) that follow it there.
///
/// [path] is the text of a [DocAddress] before any `#`.
String proseTrimmedPath(String path) {
  // A backward scan: an end-anchored RegExp is tried from every start offset,
  // which cost about 110 ms CPU per `check` on a comment-rich tree.
  var end = path.length;
  if (end > 0 && _isClosingMarkUnit(path.codeUnitAt(end - 1))) end--;
  var cut = end;
  while (true) {
    var digitsStart = cut;
    while (digitsStart > 0 && _isDigitUnit(path.codeUnitAt(digitsStart - 1))) {
      digitsStart--;
    }
    final hasDigits = digitsStart < cut;
    if (!hasDigits || digitsStart == 0) break;
    if (path.codeUnitAt(digitsStart - 1) != _colonUnit) break;
    cut = digitsStart - 1;
  }
  return path.substring(0, cut);
}

bool _isClosingMarkUnit(int unit) =>
    unit == _dotUnit ||
    unit == _commaUnit ||
    unit == _semicolonUnit ||
    unit == _colonUnit;

bool _isDigitUnit(int unit) => unit >= _zeroUnit && unit <= _nineUnit;

/// The prefix a `### Scenario <N>` heading's number carries in IDs:
/// `Scenario `.
const scenarioIdPrefix = 'Scenario ';

/// Id of the story section that holds the scenarios.
const acceptanceSectionId = 'acceptance_criteria';

/// Key of the requirement section that holds the edge cases.
const edgeCasesSectionKey = 'edge_cases';

/// The prefix an edge case's ID carries: `E`.
const edgeCaseIdPrefix = 'E';

/// Whether an ID of [prefix] is a position, not a name: an edge case's or a
/// scenario's.
bool isPositionalPrefix(String prefix) =>
    prefix == edgeCaseIdPrefix || prefix == scenarioIdPrefix;

/// Reads the ID of [prefix] at the start of [text], after one optional `**`;
/// null when [text] does not open with [prefix] and an ASCII digit.
IdRead? readItemId(String text, String prefix) =>
    readItemIdAt(text, text.startsWith('**') ? 2 : 0, prefix);

/// Reads the ID of [prefix] at index [at] of [text], in place; null when
/// [text] holds no [prefix] and ASCII digit there.
IdRead? readItemIdAt(String text, int at, String prefix) {
  if (!text.startsWith(prefix, at)) return null;
  return _readIdAt(text, prefix, at + prefix.length);
}

/// Reads the ID at the start of [text] that carries no declared prefix: the
/// letters and hyphens before its first digit, after one optional `**`, are
/// the prefix; null when [text] opens with no such prefix and digit.
IdRead? readItemIdOfWrittenPrefix(String text) {
  final prefix = _writtenPrefix.firstMatch(text)?.group(1);
  return prefix == null ? null : readItemId(text, prefix);
}

final _writtenPrefix = RegExp(r'^(?:\*\*)?([A-Za-z][A-Za-z-]*)\d');

/// Returns each item ID of [prefixes] written in [prose], in order, with its
/// offset.
///
/// An ID is a token of one of [prefixes], the longest first, so `SHA256` is
/// no ID unless a doc type's section holds the prefix `SHA`. The digits are
/// read by [readItemIdAt]: a lettered or unreadable form is no ID.
List<ItemIdAt> itemIdsInProse(String prose, {required Set<String> prefixes}) {
  final found = <ItemIdAt>[];
  final longestFirst = prefixes.toList()..sort((a, b) => b.length - a.length);
  final starts = _prefixStarts(prose, longestFirst);
  for (final prefix in longestFirst) {
    for (final at in starts?[prefix] ?? _indexesOf(prose, prefix)) {
      if (at > 0 && _endsWord(prose, at)) continue;
      if (readItemIdAt(prose, at, prefix) case final ItemId id) {
        final end = at + id.written.length;
        final overlaps = found.any(
          (f) => at < f.at + f.id.written.length && f.at < end,
        );
        if (!overlaps) found.add(ItemIdAt(at: at, id: id));
      }
    }
  }
  return found..sort((a, b) => a.at - b.at);
}

Iterable<int> _indexesOf(String prose, String prefix) sync* {
  for (
    var at = prose.indexOf(prefix);
    at >= 0;
    at = prose.indexOf(prefix, at + 1)
  ) {
    yield at;
  }
}

/// Returns, per prefix of [prefixes], its offsets in [prose] in order, found
/// in one pass over [prose] instead of one scan per prefix; null when a
/// prefix is empty or holds a non-ASCII first unit.
Map<String, List<int>>? _prefixStarts(String prose, List<String> prefixes) {
  final byFirstUnit = List<List<String>?>.filled(_asciiLimit, null);
  for (final prefix in prefixes) {
    if (prefix.isEmpty || prefix.codeUnitAt(0) >= _asciiLimit) return null;
    (byFirstUnit[prefix.codeUnitAt(0)] ??= []).add(prefix);
  }
  final starts = {for (final prefix in prefixes) prefix: <int>[]};
  for (var at = 0; at < prose.length; at++) {
    final unit = prose.codeUnitAt(at);
    if (unit >= _asciiLimit) continue;
    for (final prefix in byFirstUnit[unit] ?? const <String>[]) {
      if (prose.startsWith(prefix, at)) starts[prefix]!.add(at);
    }
  }
  return starts;
}

/// An ID of an item-ID run and its 0-based column on the line.
final class RunItem {
  const new({required this.at, required this.id});

  final int at;

  /// An [ItemId] or a [LetteredId]; an [UnreadableId] ends a run.
  final IdRead id;
}

/// The text that may stand between two IDs of a run, longest first so `, and `
/// is not read as `, `.
const _runJoiners = [', and ', ' and ', ' or ', ', ', ' to '];

/// Reads the item IDs of [prefixes] that run right after column [from] of
/// [line], the end of a citation.
///
/// The first ID follows zero or more spaces and each next one a joiner; the
/// first other text ends the run. [line] is read as written, so a code span
/// ends the run. A lettered ID joins the run; an unreadable one ends it.
List<RunItem> itemIdRunAt(
  String line,
  int from, {
  required Set<String> prefixes,
}) {
  final longestFirst = prefixes.toList()..sort((a, b) => b.length - a.length);
  final items = <RunItem>[];
  var at = from;
  while (at < line.length && line.codeUnitAt(at) == _spaceUnit) {
    at++;
  }
  while (true) {
    final id = _runIdAt(line, at, longestFirst);
    if (id == null) break;
    items.add(RunItem(at: at, id: id));
    final end = at + id.written.length;
    final joiner = _runJoiners.where((it) => line.startsWith(it, end));
    if (joiner.isEmpty) break;
    at = end + joiner.first.length;
  }
  return items;
}

/// Reads the item or lettered ID of one of [longestFirst] at [at]; null when
/// none starts there, or the form is unreadable.
IdRead? _runIdAt(String line, int at, List<String> longestFirst) {
  if (at >= line.length) return null;
  if (at > 0 && _endsWord(line, at)) return null;
  for (final prefix in longestFirst) {
    final id = readItemIdAt(line, at, prefix);
    if (id == null) continue;
    return id is UnreadableId ? null : id;
  }
  return null;
}

const _spaceUnit = 0x20;

/// Whether the character before [at] in [text] is a letter or digit.
bool _endsWord(String text, int at) {
  final unit = text.codeUnitAt(at - 1);
  return _isDigit(unit) || _letters.hasMatch(text[at - 1]);
}

/// Returns the key `check` holds an item by: `Scenario <n>` for the number
/// value of a scenario heading (`Scenario 01` repeats `Scenario 1`), else the
/// ID as written.
String itemKeyOf(IdRead id, {required bool isScenario}) => switch (id) {
  ItemId(:final number) when isScenario => '$scenarioIdPrefix$number',
  _ => id.written,
};

/// Reads the number of the `### Scenario <N>` heading item [line] opens, a
/// quoted one included, as [headingItemTextOf] reads it; null for any other
/// line.
IdRead? readScenarioHeading(String line) => switch (headingItemTextOf(line)) {
  final head? => readScenarioHead(head),
  null => null,
};

/// Reads the number of a scenario heading item's text [head], `Scenario <N>`
/// at its start; null for any other text.
IdRead? readScenarioHead(String head) {
  if (!head.startsWith(scenarioIdPrefix)) return null;
  return _readIdAt(head, scenarioIdPrefix, scenarioIdPrefix.length);
}

/// Reads the digits at [start] and any letter run that follows; a
/// digit after that run makes the form unreadable.
IdRead? _readIdAt(String text, String prefix, int start) {
  final end = _digitsEnd(text, start);
  if (end == start) return null;
  final digits = text.substring(start, end);
  final letterEnd = _lettersEnd(text, end);
  if (letterEnd == end) return ItemId(prefix: prefix, digits: digits);
  if (letterEnd < text.length && _isDigit(text.codeUnitAt(letterEnd))) {
    return UnreadableId(
      prefix: prefix,
      digits: digits,
      rest: text.substring(end, _alphanumericEnd(text, letterEnd)),
    );
  }
  return LetteredId(
    prefix: prefix,
    digits: digits,
    letters: text.substring(end, letterEnd),
  );
}

int _digitsEnd(String text, int start) {
  var end = start;
  while (end < text.length && _isDigit(text.codeUnitAt(end))) {
    end++;
  }
  return end;
}

/// The index past the run of letters and ASCII digits starting at [start].
int _alphanumericEnd(String text, int start) {
  var end = start;
  while (true) {
    final past = _lettersEnd(text, _digitsEnd(text, end));
    if (past == end) return end;
    end = past;
  }
}

/// The index past a letter run starting at [start], astral letters
/// included (the test is the code point, not the UTF-16 unit).
int _lettersEnd(String text, int start) {
  var end = start;
  while (end < text.length) {
    final width = _isHighSurrogate(text.codeUnitAt(end)) ? 2 : 1;
    final next = end + width > text.length ? text.length : end + width;
    if (!_letters.hasMatch(text.substring(end, next))) break;
    end = next;
  }
  return end;
}

bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

// MARK: - Link targets

/// A markdown link target read through the grammar.
sealed class LinkTargetForm;

/// A target opening with a scheme, any scheme.
final class SchemeLink extends LinkTargetForm {
  new(this.scheme);

  /// The scheme, lower case.
  final String scheme;
}

/// A target whose `//` opens the path: a protocol-relative authority.
final class AuthorityLink extends LinkTargetForm;

/// A target whose path opens with `/`.
final class RootedLink extends LinkTargetForm;

/// A target relative to the linking doc.
final class RelativeLink extends LinkTargetForm {
  new({
    required this.segments,
    required this.anchor,
    required this.rawAnchor,
    required this.pathEnd,
  });

  /// The path split on `/`, each segment percent-decoded; empty
  /// for `#x`, `?q`.
  final List<String> segments;

  /// The fragment decoded as a segment is; null with no `#`; `''` for `#`
  /// alone (the doc's top).
  final String? anchor;

  /// The text after the first `#` as written, escapes kept; null with no `#`.
  final String? rawAnchor;

  /// The index in the href as written where the path ends: where `?` or `#`
  /// begins, else the href's length.
  final int pathEnd;
}

/// Reads [href] as a link target form; every target reads as one of them.
LinkTargetForm readLinkTarget(String href) {
  final fragmentAt = href.indexOf('#');
  final beforeFragment = fragmentAt < 0 ? href : href.substring(0, fragmentAt);
  final rawAnchor = fragmentAt < 0 ? null : href.substring(fragmentAt + 1);
  final anchor = rawAnchor == null ? null : percentDecoded(rawAnchor);
  final schemeEnd = schemeEndOf(beforeFragment);
  if (schemeEnd > 0) {
    return SchemeLink(beforeFragment.substring(0, schemeEnd - 1).toLowerCase());
  }
  if (beforeFragment.startsWith('//')) return AuthorityLink();
  if (beforeFragment.startsWith('/')) return RootedLink();
  final queryAt = beforeFragment.indexOf('?');
  final path = queryAt < 0
      ? beforeFragment
      : beforeFragment.substring(0, queryAt);
  return RelativeLink(
    segments: path.isEmpty
        ? const <String>[]
        : [for (final segment in path.split('/')) percentDecoded(segment)],
    anchor: anchor,
    rawAnchor: rawAnchor,
    pathEnd: path.length,
  );
}

/// One code unit of a destination as decoding reads it, and the range of the
/// text written for it.
final class _ReadUnit {
  const new({required this.code, required this.start, required this.end});

  final int code;
  final int start;
  final int end;
}

const _backslash = 0x5C;
const _hash = 0x23;
const _questionMark = 0x3F;
const _openParen = 0x28;
const _closeParen = 0x29;
const _greaterThan = 0x3E;

/// The code a character reference decodes to that is neither `#` nor `?`.
const _otherCode = -1;

/// The character references `markdown` 7.3.1 decodes in a destination, the
/// pattern of its `decodeHtmlCharacters`, which it does not export.
final _characterReference = RegExp(
  '&(?:([a-z0-9]+)|#([0-9]{1,7})|#x([a-f0-9]{1,6}));',
  caseSensitive: false,
);

/// The named references to `#` and `?` in `markdown` 7.3.1's entity table.
const Map<String, int> _namedSplitters = {
  '&num;': _hash,
  '&quest;': _questionMark,
};

/// Returns the parts of [written], a link destination as written, angle
/// brackets left out, read as `markdown` 7.3.1 reads a [kind] destination.
///
/// A `#` or `?` the href takes from a backslash escape or a character
/// reference splits where the text written for it starts and ends; a percent
/// escape splits nothing.
DestinationParts destinationPartsOf(String written, DestinationKind kind) {
  int? pathEnd;
  final units = _punctuationUnescaped(_parserUnescaped(written, kind));
  for (final _ReadUnit(:code, :start, :end) in _referencesDecoded(units)) {
    if (code == _questionMark) pathEnd ??= start;
    if (code == _hash) {
      return DestinationParts(pathEnd: pathEnd ?? start, anchorStart: end);
    }
  }
  return DestinationParts(
    pathEnd: pathEnd ?? written.length,
    anchorStart: null,
  );
}

/// Returns [written], a [kind] destination as written, angle brackets left
/// out, as `markdown`'s link parser hands it to `LinkSyntax.createNode`.
String parsedDestinationOf(String written, DestinationKind kind) =>
    String.fromCharCodes([
      for (final _ReadUnit(:code) in _parserUnescaped(written, kind)) code,
    ]);

/// The units of [written] after the link parser of a [kind] destination
/// drops the backslash before a backslash or a delimiter it may hold.
List<_ReadUnit> _parserUnescaped(String written, DestinationKind kind) {
  final dropsBefore = switch (kind) {
    DestinationKind.inline => const {_backslash, _openParen, _closeParen},
    DestinationKind.angleInline => const {_backslash, _greaterThan},
    DestinationKind.definition => const <int>{},
  };
  final units = <_ReadUnit>[];
  for (var i = 0; i < written.length; i++) {
    final code = written.codeUnitAt(i);
    final next = i + 1 < written.length ? written.codeUnitAt(i + 1) : null;
    if (code != _backslash || next == null) {
      units.add(_ReadUnit(code: code, start: i, end: i + 1));
      continue;
    }
    if (dropsBefore.contains(next)) {
      units.add(_ReadUnit(code: next, start: i, end: i + 2));
    } else {
      units
        ..add(_ReadUnit(code: code, start: i, end: i + 1))
        ..add(_ReadUnit(code: next, start: i + 1, end: i + 2));
    }
    // The parser takes the unit after a backslash as it is, never again.
    i++;
  }
  return units;
}

/// [units] after `markdown`'s `escapePunctuation`: a backslash before ASCII
/// punctuation drops, its text joining the unit after it.
List<_ReadUnit> _punctuationUnescaped(List<_ReadUnit> units) {
  final unescaped = <_ReadUnit>[];
  for (var i = 0; i < units.length; i++) {
    final unit = units[i];
    if (unit.code == _backslash &&
        i + 1 < units.length &&
        _isAsciiPunctuation(units[i + 1].code)) {
      final next = units[i + 1];
      unescaped.add(
        _ReadUnit(code: next.code, start: unit.start, end: next.end),
      );
      i++;
      continue;
    }
    unescaped.add(unit);
  }
  return unescaped;
}

/// [units] with each character reference read as the one unit it decodes
/// to, its text the reference's.
Iterable<_ReadUnit> _referencesDecoded(List<_ReadUnit> units) sync* {
  final text = String.fromCharCodes([for (final unit in units) unit.code]);
  var at = 0;
  for (final match in _characterReference.allMatches(text)) {
    yield* units.getRange(at, match.start);
    yield _ReadUnit(
      code: _referenceCode(match),
      start: units[match.start].start,
      end: units[match.end - 1].end,
    );
    at = match.end;
  }
  yield* units.getRange(at, units.length);
}

/// The code unit [match], a character reference, decodes to when that is a
/// `#` or a `?`; another code otherwise.
int _referenceCode(Match match) {
  if (match[1] != null) return _namedSplitters[match[0]] ?? _otherCode;
  final decimal = match[2];
  return decimal != null ? int.parse(decimal) : int.parse(match[3]!, radix: 16);
}

bool _isAsciiPunctuation(int code) =>
    (code >= 0x21 && code <= 0x2F) ||
    (code >= 0x3A && code <= 0x40) ||
    (code >= 0x5B && code <= 0x60) ||
    (code >= 0x7B && code <= 0x7E);

/// Returns the index past the `:` of a scheme at [start] of [text], or -1
/// when none opens there: an ASCII letter, then letters, digits, `+`, `-`,
/// `.`, then `:`.
int schemeEndOf(String text, [int start = 0]) {
  if (start >= text.length || !_isAsciiLetter(text.codeUnitAt(start))) {
    return -1;
  }
  var i = start + 1;
  for (; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (_isAsciiLetter(code) || _isDigit(code)) continue;
    if (code == 0x2B || code == 0x2D || code == 0x2E) continue; // + - .
    break;
  }
  return i < text.length && text.codeUnitAt(i) == 0x3A ? i + 1 : -1;
}

bool _isAsciiLetter(int code) =>
    (code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A);

final _webLink = RegExp('^https?://', caseSensitive: false);

/// Whether [text] opens with an `http://` or `https://` web address.
bool isWebLink(String text) => _webLink.hasMatch(text);

final _rootedOrDrivePath = RegExp(r'^(?:[/\\]|[A-Za-z]:)');

/// Whether [path] opens with a `/` or `\`, or a drive letter and `:`: a path
/// that is not relative to the folder it is read in.
bool isRootedOrDrivePath(String path) => _rootedOrDrivePath.hasMatch(path);

/// Returns, keyed by its index in [ids], the next free ID of each
/// [LetteredId], counted per prefix in list order: the
/// highest number of that prefix plus one, plus one per earlier
/// [LetteredId] of that prefix, zero-padded to the digit count of that
/// highest number (1 when none).
///
/// The highest number is the highest of an [ItemId] in [ids] or an entry of
/// [retired]. An edge case or a scenario takes its position, so it gives no
/// next free ID and counts toward none.
Map<int, String> nextFreeIds(
  List<IdRead> ids, {
  Set<String> retired = const {},
}) {
  final highest = <String, BigInt>{};
  final digitWidth = <String, int>{};
  void hold(ItemId id) {
    final current = highest[id.prefix];
    if (current != null && id.number <= current) return;
    highest[id.prefix] = id.number;
    digitWidth[id.prefix] = id.digits.length;
  }

  for (final id in ids) {
    if (id is ItemId && !isPositionalPrefix(id.prefix)) hold(id);
  }
  for (final entry in retired) {
    final id = readItemIdOfWrittenPrefix(entry);
    if (id is ItemId && id.written == entry && !isPositionalPrefix(id.prefix)) {
      hold(id);
    }
  }
  final nextOf = <int, String>{};
  final takenPerPrefix = <String, int>{};
  for (var i = 0; i < ids.length; i++) {
    final id = ids[i];
    if (id is! LetteredId || isPositionalPrefix(id.prefix)) continue;
    final taken = takenPerPrefix[id.prefix] ?? 0;
    takenPerPrefix[id.prefix] = taken + 1;
    final base = (highest[id.prefix] ?? BigInt.zero) + BigInt.from(taken + 1);
    final width = digitWidth[id.prefix] ?? 1;
    nextOf[i] = '${id.prefix}${base.toString().padLeft(width, '0')}';
  }
  return nextOf;
}

/// A scenario ref: `S<N>` of the own story when [storyName] is
/// null, else `<story Name>#S<N>`.
final class ScenarioRef {
  const new(this.number, {this.storyName});

  /// Prefix `S`; a LetteredId names no scenario.
  final IdRead number;

  final String? storyName;

  /// The scenario number; null for a LetteredId.
  BigInt? get scenario => number is ItemId ? (number as ItemId).number : null;

  /// `S<N>` or `<story Name>#S<N>`, as written.
  String get label =>
      storyName == null ? number.written : '$storyName#${number.written}';
}

/// Reads [text], whole, as `S<N>` or `<story Name>#S<N>`; null for any other
/// text.
ScenarioRef? readScenarioRef(String text) {
  final hash = text.indexOf('#');
  final storyPart = hash < 0 ? null : text.substring(0, hash);
  if (storyPart != null && storyPart.isEmpty) return null;
  if (storyPart != null && storyPart.contains(' ')) return null;
  final number = _readNumberPart(hash < 0 ? text : text.substring(hash + 1));
  if (number == null) return null;
  return ScenarioRef(number, storyName: storyPart);
}

/// A keyed unit address, `<doc address>#<section key>/<key>`: a `###` block
/// by its heading anchor or a table row by its first cell.
final class KeyedUnitAddress {
  const new({required this.doc, required this.sectionKey, required this.key});

  /// The doc address, its `#` suffix included.
  final DocAddress doc;

  /// The text between the `#` and the first `/` after it.
  final String sectionKey;

  /// The text after that `/`, which may hold `/` itself.
  final String key;
}

/// Reads [text] as a keyed unit address; null when its `#` suffix holds no
/// `/` or leaves the section key or the key empty.
KeyedUnitAddress? readKeyedUnitAddress(String text) {
  final address = readDocAddress(text);
  final suffix = address.sectionKey;
  final slash = suffix?.indexOf('/') ?? -1;
  if (suffix == null || slash <= 0 || slash == suffix.length - 1) return null;
  return KeyedUnitAddress(
    doc: address,
    sectionKey: suffix.substring(0, slash),
    key: suffix.substring(slash + 1),
  );
}

/// The doc and section a fix line `Fix: <doc name>#<section key>` names.
final class FixReference {
  const new({required this.docName, required this.sectionKey});

  final String docName;
  final String sectionKey;
}

final _fixReference = RegExp(r'^Fix: ([^\s#]+)#([^\s#]+)$');

/// Reads [line], whole, as `Fix: <doc name>#<section key>`; null for any other
/// text.
FixReference? readFixReference(String line) {
  final match = _fixReference.firstMatch(line);
  if (match == null) return null;
  return FixReference(docName: match[1]!, sectionKey: match[2]!);
}

/// Reads a journey `step:` value, whole, as `<story Name>#S<N>`.
ScenarioRef? readStepTargetValue(String value) {
  final ref = readScenarioRef(value);
  return ref?.storyName == null ? null : ref;
}

/// Reads [value], whole, as the `<story Name> S<N>` step form of 2.2.3 and
/// before, one space between.
///
/// Only the step migration and the refusal message read it.
ScenarioRef? readSpacedStepTarget(String value) {
  final space = value.lastIndexOf(' ');
  if (space <= 0) return null;
  final storyName = value.substring(0, space);
  if (storyName.contains(' ')) return null;
  final number = _readNumberPart(value.substring(space + 1));
  if (number == null) return null;
  return ScenarioRef(number, storyName: storyName);
}

/// A journey `step:` line's text read as a value and, for a link, its target.
final class StepLine {
  const new({required this.value, this.destination, this.text});

  /// The `<story Name>#S<N>` text: a link's text, else the line as written.
  final String value;

  /// The link's destination; null when the line is no whole inline link.
  final String? destination;

  /// The link's text as written, between the first `[` and the first `](`;
  /// null when the line is no whole inline link.
  final String? text;
}

/// Reads [written], the text after `step:`, as one whole inline link or as
/// plain text.
///
/// The `markdown` inline parser decides what a link is, as it does for every
/// other link reader; [StepLine.destination] is its `href`.
StepLine readStepLine(String written) {
  if (!written.startsWith('[')) return StepLine(value: written);
  final nodes = Document(extensionSet: ExtensionSet.gitHubFlavored)
      .parseInline(written);
  if (nodes case [Element(tag: 'a', :final attributes) && final link]) {
    if (attributes['href'] case final href?) {
      final close = written.indexOf('](');
      return StepLine(
        value: link.textContent,
        destination: href,
        text: close < 0 ? null : written.substring(1, close),
      );
    }
  }
  return StepLine(value: written);
}

/// Reads `S<N>` [text], whole; any text past the ID reads as null.
IdRead? _readNumberPart(String text) {
  if (!text.startsWith('S')) return null;
  final id = _readIdAt(text, 'S', 1);
  return id != null && id.written.length == text.length ? id : null;
}

/// The first word of a `confirmed` entry (domain:consistency_check
/// LinkLabel).
sealed class LinkLabel {
  const new();

  String get written;

  /// The link the label names, which an entry and a link match by.
  String get identity => written;
}

final class ScenarioLabel extends LinkLabel {
  const new(this.ref);

  final ScenarioRef ref;

  @override
  String get written => ref.label;

  /// `S<value>` or `<story Name>#S<value>`, so `a/b#S09` names `a/b#S9`;
  /// a lettered number as written.
  @override
  String get identity {
    final scenario = ref.scenario;
    if (scenario == null) return written;
    final storyName = ref.storyName;
    return storyName == null ? 'S$scenario' : '$storyName#S$scenario';
  }
}

/// An id `NFR-`, letters, digits, as `NFR-P01`.
final class NfrLabel extends LinkLabel {
  const new(this.id);

  final String id;

  @override
  String get written => id;
}

/// An FR ref: a Name of 2 or more slugs, as `login/email_login`.
final class FrRefLabel extends LinkLabel {
  const new(this.name);

  final String name;

  @override
  String get written => name;
}

/// An override address: `<doc type>:<name>#<item ID>`.
final class OverrideLabel extends LinkLabel {
  const new(this.address, this.itemId);

  /// The doc the address names, never looked up.
  final DocAddress address;

  /// The item ID after the `#`, as written.
  final String itemId;

  @override
  String get written => '${address.docPart}#$itemId';
}

/// Reads [text], whole, as a `confirmed` entry's first word.
LinkLabel? readLinkLabel(String text) {
  final override = _readOverrideLabel(text);
  if (override != null) return override;
  final scenario = readScenarioRef(text);
  if (scenario != null) return ScenarioLabel(scenario);
  if (_isNfrId(text)) return NfrLabel(text);
  if (DocAddress(body: text).isReferenceWithoutLookup) return FrRefLabel(text);
  return null;
}

/// Returns the [LinkLabel.identity] of [label], or [label] as written when
/// it reads as no link label.
///
/// Every reader that matches a `confirmed` entry to its link compares this.
String linkIdentityOf(String label) => readLinkLabel(label)?.identity ?? label;

final _leadingLinkTarget = RegExp(r'^\[[^\]]*\]\(([^)\s]*)');

/// Returns the target of the markdown link that opens [text], as written, or
/// null when [text] opens with no link.
String? readLeadingLinkTarget(String text) =>
    _leadingLinkTarget.firstMatch(text)?.group(1);

final _trailingLinkGroup = RegExp(r'\s*\(\[[^\]]*\]\([^)]*\)\)\s*$');

/// Returns [text] without the parenthesized markdown link that closes it,
/// `([label](target))`, and the space before it; [text] as is when none does.
String withoutTrailingLinkGroup(String text) =>
    text.replaceFirst(_trailingLinkGroup, '');

/// Reads [text], whole, as `<doc type>:<name>#<item ID>`; null for any other
/// text, a lettered or unreadable ID included.
OverrideLabel? _readOverrideLabel(String text) {
  final address = readDocAddress(text);
  final key = address.sectionKey;
  if (address.typeId == null || !address.isName || key == null) return null;
  final prefixEnd = _firstDigitAt(key);
  if (prefixEnd <= 0) return null;
  final id = readItemIdAt(key, 0, key.substring(0, prefixEnd));
  if (id is! ItemId || id.written.length != key.length) return null;
  return OverrideLabel(address, key);
}

bool _isNfrId(String text) {
  const open = 'NFR-';
  if (!text.startsWith(open)) return false;
  final lettersEnd = _lettersEnd(text, open.length);
  if (lettersEnd == open.length) return false;
  final digitsStart = lettersEnd;
  var i = digitsStart;
  while (i < text.length && _isDigit(text.codeUnitAt(i))) {
    i++;
  }
  return i > digitsStart && i == text.length;
}
