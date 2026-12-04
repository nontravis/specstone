import 'package:specstone_core/src/doc_model/reference_grammar.dart'
    show namesDocPath, readBaseSuffix;
import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';

final _asciiDigits = RegExp(r'^[0-9]+$');

/// What one read command prints: its text form and its JSON form.
base class ReadAnswer {
  const new({
    required this.text,
    required this.json,
    this.warnings = const [],
    this.exitStatus = 0,
  });

  /// The text printed on `out` without `--json`.
  final String text;

  /// The object printed on `out` under `--json`, before `warnings` joins it.
  final Map<String, Object> json;

  /// Warnings the answer adds to the session's.
  final List<String> warnings;

  /// The process exit status of the command.
  final int exitStatus;
}

/// Returns the name that [doc] prints as: `<doc type>:<name>` when that names
/// one doc of [index], else its DocPath.
String printedName(DocIndex index, IndexedDoc doc) => index.addressOf(doc);

const _arrowOpen = '==>';
const _arrowClose = '<==';
const _namingOpen = '$_arrowOpen ';
const _namingClose = ' $_arrowClose';
const _namingSeparator = ' · ';
const _namingFieldPart = 'field ';
const _namingTitlePart = 'title';
const _namingUnchangedPart = 'unchanged';
const _namingSummaryPart = 'summary';
const _namingRemovedPart = 'removed ';
const _namingFieldSeparator = '$_namingSeparator$_namingFieldPart';
const _namingTitleSeparator = '$_namingSeparator$_namingTitlePart';

/// The parts that close a naming line, in the order to drop them from its end.
const _closingParts = [
  '$_namingSeparator$_namingSummaryPart',
  '$_namingSeparator$_namingUnchangedPart',
];

final _lineEndBlanks = RegExp(r'[ \t]+$');

/// The ` · base <hash>` tail the naming line carried before the base moved
/// onto the name.
final _oldBaseTail = RegExp(
  '${RegExp.escape(_namingSeparator)}base [0-9a-f]{12}\$',
);

/// Returns the line that heads the text of [doc] in `get`, `set`, `refs`, and
/// `context`: `==> <doc type>:<name>[#<key>]@<base> · <DocPath>[#<key>] <==`.
///
/// The path part names the target a [base] belongs to: `<DocPath>#<sectionKey>`
/// for a section (`_lead` for the lead), else `<DocPath>`; a section key also
/// follows the name, and a [base] follows that as `@<base>`. An [itemId]
/// follows the name in place of the key, so an item reads
/// `<name>#<ID> · <DocPath>#<sectionKey>`. A [fieldId] adds
/// ` · field <id>` and a [title] adds ` · title`, at most one of the three.
/// [unchanged] adds ` · unchanged`, [summary] adds ` · summary`, and a
/// [removed] list adds ` · removed ` and its entries joined by `, `, in that
/// order before the closing ` <==`.
String namingLine(
  DocIndex index,
  IndexedDoc doc, {
  String? sectionKey,
  String? itemId,
  String? fieldId,
  bool title = false,
  String? base,
  bool unchanged = false,
  bool summary = false,
  List<String>? removed,
}) {
  assert(
    [sectionKey != null, fieldId != null, title].where((set) => set).length <=
        1,
    'a naming line names one target: a section, a field, or the title',
  );
  final path = sectionKey == null ? doc.docPath : '${doc.docPath}#$sectionKey';
  final key = switch ((itemId, sectionKey)) {
    (final id?, _) => '#$id',
    (_, final section?) => '#$section',
    _ => '',
  };
  return '$_namingOpen${printedName(index, doc)}$key'
      '${base == null ? '' : '@$base'}$_namingSeparator$path'
      '${fieldId == null ? '' : '$_namingSeparator$_namingFieldPart$fieldId'}'
      '${title ? '$_namingSeparator$_namingTitlePart' : ''}'
      '${unchanged ? '$_namingSeparator$_namingUnchangedPart' : ''}'
      '${summary ? '$_namingSeparator$_namingSummaryPart' : ''}'
      '${removed == null ? '' : _removedPart(removed)}$_namingClose';
}

/// The file whose Specstone block loads the docs a stub stands for.
const stubLoadedBy = 'CLAUDE.md';

const _stubLoadedByPart = '${_namingSeparator}loaded by $stubLoadedBy';

/// Returns the line that stands for an imported [doc] in a bundle:
/// `==> <doc type>:<name> · <DocPath> · loaded by CLAUDE.md <==`.
String stubLine(DocIndex index, IndexedDoc doc) =>
    stubLineOf(printedName(index, doc), doc.docPath);

/// Returns the stub line of the doc at [docPath] that prints as [name].
String stubLineOf(String name, String docPath) =>
    '$_namingOpen$name$_namingSeparator$docPath$_stubLoadedByPart'
    '$_namingClose';

/// Returns the closing-list name of an imported [doc]:
/// `<doc type>:<name> · loaded by CLAUDE.md`.
String stubListName(DocIndex index, IndexedDoc doc) =>
    '${printedName(index, doc)}$_stubLoadedByPart';

String _removedPart(List<String> removed) =>
    '$_namingSeparator$_namingRemovedPart${removed.join(', ')}';

/// What [readNamingLine] reads from a naming line.
final class NamingLine {
  const new({
    required this.path,
    this.base,
    this.fieldId,
    this.isTitle = false,
  });

  /// The path part as written, with any `#<key>`.
  final String path;

  /// The base hash when the name ends in `@<hash>`, else null.
  final String? base;

  /// The id of a ` · field <id>` part, else null.
  final String? fieldId;

  /// Whether the line has a ` · title` part.
  final bool isTitle;
}

/// A naming line less its arrows and closing parts.
final class _NamingHead {
  const new({required this.text, required this.hasClosingPart});

  final String text;
  final bool hasClosingPart;
}

_NamingHead? _headOf(String line) {
  final text = line.replaceFirst(_lineEndBlanks, '');
  if (text.length < _namingOpen.length + _namingClose.length ||
      !text.startsWith(_namingOpen) ||
      !text.endsWith(_namingClose)) {
    return null;
  }
  var head = text.substring(
    _namingOpen.length,
    text.length - _namingClose.length,
  );
  var hasClosingPart = false;
  final removedAt = head.lastIndexOf('$_namingSeparator$_namingRemovedPart');
  if (removedAt >= 0) {
    head = head.substring(0, removedAt);
    hasClosingPart = true;
  }
  for (final part in _closingParts) {
    if (head.endsWith(part)) {
      head = head.substring(0, head.length - part.length);
      hasClosingPart = true;
    }
  }
  return _NamingHead(text: head, hasClosingPart: hasClosingPart);
}

/// Returns whether [line] is a naming line in the old form, one that ends in
/// ` · base <hash>` instead of carrying the hash as `@<hash>` on the name.
bool hasOldBaseTail(String line) =>
    _headOf(line)?.text.contains(_oldBaseTail) ?? false;

/// Returns what [line], its trailing spaces and tabs dropped, names, or null
/// when it is no naming line, holds the old ` · base <hash>` tail, or its path
/// is empty.
///
/// It opens `==> ` at column 0 and closes ` <==`; the known tails come off the
/// right end first, then `path` is what follows the name part, so a path
/// holding ` · ` reads whole. A guide's `==> <type> <==` has the text between
/// the arrows as its path. `base` is the `@<hash>` that ends the name part,
/// left null by an ` · unchanged`, ` · summary`, or ` · removed …` tail.
NamingLine? readNamingLine(String line) {
  final read = _headOf(line);
  if (read == null || read.text.contains(_oldBaseTail)) return null;
  var head = read.text;
  final isTitle = head.endsWith(_namingTitleSeparator);
  if (isTitle) {
    head = head.substring(0, head.length - _namingTitleSeparator.length);
  }
  String? fieldId;
  final fieldAt = head.lastIndexOf(_namingFieldSeparator);
  if (fieldAt >= 0) {
    final id = head.substring(fieldAt + _namingFieldSeparator.length);
    if (id.isNotEmpty && !id.contains(' ')) {
      fieldId = id;
      head = head.substring(0, fieldAt);
    }
  }

  final named = _splitName(head);
  if (named.path.isEmpty) return null;
  return NamingLine(
    path: named.path,
    base: read.hasClosingPart ? null : named.base,
    fieldId: fieldId,
    isTitle: isTitle,
  );
}

/// Returns whether [line] opens with `==>` at column 0 and, once trailing
/// white space of any kind drops, ends with `<==`.
///
/// Every line [readNamingLine] reads has the shape; a line that has it and
/// reads as none is a naming line written wrong, such as one with no space
/// before `<==`.
bool hasNamingLineShape(String line) {
  final text = line.trimRight();
  return text.length >= _arrowOpen.length + _arrowClose.length &&
      text.startsWith(_arrowOpen) &&
      text.endsWith(_arrowClose);
}

/// Returns whether [text] can sit between a naming line's arrows: one line
/// that holds no closing ` <==` of its own.
bool fitsNamingLine(String text) =>
    !text.contains('\n') &&
    !text.contains('\r') &&
    !text.contains(' $_arrowClose');

/// The path and base of a naming line whose tails are gone.
final class _NameAndPath {
  const new({required this.path, required this.base});

  final String path;
  final String? base;
}

/// Splits [head] where the name part ends: at the ` · ` after which the rest
/// is the path the name part, less its `@<hash>`, names; else at the first.
_NameAndPath _splitName(String head) {
  var at = head.indexOf(_namingSeparator);
  while (at > 0) {
    final name = readBaseSuffix(head.substring(0, at));
    final rest = head.substring(at + _namingSeparator.length);
    final bare = name?.rest ?? head.substring(0, at);
    if (namesDocPath(bare, rest)) {
      return _NameAndPath(path: rest, base: name?.hash);
    }
    at = head.indexOf(_namingSeparator, at + 1);
  }
  at = head.indexOf(_namingSeparator);
  if (at < 0) return _NameAndPath(path: head, base: null);
  return _NameAndPath(
    path: head.substring(at + _namingSeparator.length),
    base: readBaseSuffix(head.substring(0, at))?.hash,
  );
}

/// Returns the one-line description of [doc].
///
/// It is the printed name, ` — <title>` when there is one, then
/// ` · ` and its status, `draft`, and size in tokens, each when it applies.
String docLine(DocIndex index, IndexedDoc doc) =>
    docLineWithStatus(index, doc, statusPartOf(index, doc, null));

/// Returns [doc]'s line as [docLine] prints it, with [status] in its status
/// part: the one status, or each code target's `<target>: <status>` joined
/// by `, `.
String docLineWithStatus(DocIndex index, IndexedDoc doc, String? status) {
  final title = doc.title;
  final parts = [?status, if (doc.isDraft) 'draft', '${doc.tokens} tokens'];
  return '${printedName(index, doc)}${title == null ? '' : ' — $title'}'
      ' · ${parts.join(' · ')}';
}

/// Returns the status part of [doc]'s line: each code target's status,
/// `<target>: <status>` joined by `, ` in [DocIndex.targetNames] order, or
/// the one status alone with one target or a picked [codeTarget].
String? statusPartOf(DocIndex index, IndexedDoc doc, String? codeTarget) {
  if (!index.hasTwins || codeTarget != null) {
    return index.statusOf(doc, codeTarget: codeTarget);
  }
  if (!isStatusTracked(doc)) return doc.writtenStatus;
  return [
    for (final name in index.targetNames)
      '$name: ${index.statusOf(doc, codeTarget: name)}',
  ].join(', ');
}

/// Whether [doc] holds a status per code target: a feature, story, or FR.
bool isStatusTracked(IndexedDoc doc) => switch (doc.docTypeId) {
  featureType || storyType || frType => true,
  _ => false,
};

/// Returns [doc]'s JSON object, its status per code target under `statuses`
/// where [index] names two or more and no target is picked, else its one
/// `status`.
Map<String, Object> docJsonWithStatuses(
  DocIndex index,
  IndexedDoc doc,
  String? codeTarget,
) {
  final withStatuses =
      index.hasTwins && codeTarget == null && isStatusTracked(doc);
  return {
    'name': doc.name,
    'docType': ?doc.docTypeId,
    'path': doc.docPath,
    'title': ?doc.title,
    if (withStatuses)
      'statuses': {
        for (final name in index.targetNames)
          name: ?index.statusOf(doc, codeTarget: name),
      }
    else
      'status': ?index.statusOf(doc, codeTarget: codeTarget),
    'draft': doc.isDraft,
    'tokens': doc.tokens,
  };
}

/// Returns the JSON object describing [doc], leaving out each absent key.
Map<String, Object> docJson(DocIndex index, IndexedDoc doc) =>
    docJsonWithStatuses(index, doc, null);

/// Returns the fault for a command given no [what].
///
/// The message reads `<command> needs <what>, such as <example>`.
IndexFault missingArgument(String command, String what, String example) =>
    IndexFault(
      IndexFaultCode.argumentMissing,
      '$command needs $what, such as $example',
    );

/// Returns [value] as the positive integer [option] takes, or null for null.
///
/// Throws an [IndexFault] unless [value] is ASCII digits worth at least 1.
int? parsePositiveOption(String option, String? value) {
  if (value == null) return null;
  final parsed = _asciiDigits.hasMatch(value) ? int.tryParse(value) : null;
  if (parsed == null || parsed < 1) {
    throw IndexFault(
      IndexFaultCode.argumentInvalid,
      '$option takes a positive integer, not $value',
    );
  }
  return parsed;
}
