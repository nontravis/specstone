import 'dart:math';

import 'package:specstone_core/src/index_query/indexed_doc.dart';

/// The most close docs a `doc_not_found` names.
const closeNameCap = 3;

/// The fewest characters a `search` query holds.
const minQueryLength = 3;

const _docsPrefix = 'docs/';

/// Returns [typed] as a name or folder: less a leading `./`, the docs root
/// folder, and trailing `/`.
String normalizedName(String typed) {
  var text = typed;
  if (text.startsWith('./')) text = text.substring(2);
  if (text.startsWith(_docsPrefix)) text = text.substring(_docsPrefix.length);
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Returns the text of [name] after its last `/`.
String lastSegmentOf(String name) => name.substring(name.lastIndexOf('/') + 1);

/// Returns up to [closeNameCap] of [docs] closest to [typed], closest first,
/// each once at its first tier.
///
/// [docs] is in tree order. A [typeId] keeps the docs of that doc type.
/// Tiers: the docs a folder named by [typed] holds, those held right in it
/// first, then by depth; the names within an edit distance of a third of
/// the typed length, on the whole name or its last segment; the names that
/// hold the last segment of [typed] as a segment or a prefix. [docPathOfFile]
/// reads a path from the working directory to the DocPath of the file it names.
List<IndexedDoc> closeDocs(
  List<IndexedDoc> docs,
  String typed, {
  String? typeId,
  String? Function(String path)? docPathOfFile,
}) {
  final text = normalizedName(typed);
  if (text.isEmpty) return const [];
  final kept = [
    for (final doc in docs)
      if (typeId == null || doc.docTypeId == typeId) doc,
  ];
  final named = [
    for (final doc in kept)
      if (doc.docTypeId != null) doc,
  ];
  final found = <String, IndexedDoc>{};
  void take(Iterable<IndexedDoc> tier) {
    for (final doc in tier) {
      if (found.length == closeNameCap) return;
      found.putIfAbsent(doc.docPath, () => doc);
    }
  }

  take(_inFolder(kept, text, typed, docPathOfFile));
  take(_typos(named, text));
  take(_segments(named, text));
  return found.values.toList();
}

Iterable<IndexedDoc> _inFolder(
  List<IndexedDoc> docs,
  String folder,
  String typed,
  String? Function(String path)? docPathOfFile,
) {
  final wanted = folder.split('/');
  final ranked = _rankedByDepth(docs, wanted);
  if (ranked.isNotEmpty || docPathOfFile == null || !typed.contains('/')) {
    return ranked;
  }
  final anchors = _foldersFromWorkingDirectory(docs, typed, docPathOfFile);
  return _rankedByDepth(docs, null, anchors: anchors);
}

/// Returns the docs below the folder [wanted] names inside their DocPath, or
/// below one of [anchors], the folders held right in them first, then by
/// depth, then tree order.
List<IndexedDoc> _rankedByDepth(
  List<IndexedDoc> docs,
  List<String>? wanted, {
  Set<String> anchors = const {},
}) {
  final ranked = <(int, int, IndexedDoc)>[];
  for (var i = 0; i < docs.length; i++) {
    final depth = wanted != null
        ? _depthBelow(docs[i].docPath, wanted)
        : _depthBelowAnchor(docs[i].docPath, anchors);
    if (depth >= 0) ranked.add((depth, i, docs[i]));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final (_, _, doc) in ranked) doc];
}

/// Returns how many folders [docPath] sits below the folder [wanted] names,
/// or -1 when no folder of it matches.
int _depthBelow(String docPath, List<String> wanted) {
  final folders = docPath.split('/')..removeLast();
  for (var i = 0; i + wanted.length <= folders.length; i++) {
    var matches = true;
    for (var j = 0; j < wanted.length && matches; j++) {
      matches = folders[i + j] == wanted[j];
    }
    if (matches) return folders.length - (i + wanted.length);
  }
  return -1;
}

int _depthBelowAnchor(String docPath, Set<String> anchors) {
  final folders = docPath.split('/')..removeLast();
  for (var end = folders.length; end > 0; end--) {
    if (anchors.contains(folders.take(end).join('/'))) {
      return folders.length - end;
    }
  }
  return -1;
}

/// Returns the folders that hold a doc and that [typed], a path from the
/// working directory, names.
Set<String> _foldersFromWorkingDirectory(
  List<IndexedDoc> docs,
  String typed,
  String? Function(String path) docPathOfFile,
) {
  final folder = typed.endsWith('/') ? typed : '$typed/';
  final probed = <String>{};
  final anchors = <String>{};
  for (final doc in docs) {
    final slash = doc.docPath.lastIndexOf('/');
    if (slash < 0 || !probed.add(doc.docPath.substring(0, slash))) continue;
    final file = doc.docPath.substring(slash + 1);
    if (docPathOfFile('$folder$file') == doc.docPath) {
      anchors.add(doc.docPath.substring(0, slash));
    }
  }
  return anchors;
}

/// Returns the docs whose Name, or last segment of it, is a typo of [text],
/// nearest first, then tree order.
Iterable<IndexedDoc> _typos(List<IndexedDoc> docs, String text) {
  final lower = text.toLowerCase();
  final lowerLast = lastSegmentOf(lower);
  final ranked = <(int, int, IndexedDoc)>[];
  for (var i = 0; i < docs.length; i++) {
    final name = docs[i].name.toLowerCase();
    final distances = [
      ?_within(lower, name),
      ?_within(lowerLast, lastSegmentOf(name)),
    ];
    if (distances.isNotEmpty) ranked.add((distances.reduce(min), i, docs[i]));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final (_, _, doc) in ranked) doc];
}

/// Returns the distance of [typed] to [name] when it is at most a third of
/// the length of [typed], at least 3; else null.
int? _within(String typed, String name) =>
    boundedDistance(typed, name, max(typed.length, 3) ~/ 3);

/// Returns the docs whose Name holds the last segment of [text] as a whole
/// segment, or, with 3 or more characters, as the start of a segment; the
/// shorter names first, then tree order.
Iterable<IndexedDoc> _segments(List<IndexedDoc> docs, String text) {
  final last = lastSegmentOf(text).toLowerCase();
  if (last.isEmpty) return const [];
  final ranked = <(int, int, IndexedDoc)>[];
  for (var i = 0; i < docs.length; i++) {
    final segments = docs[i].name.toLowerCase().split('/');
    final holds = segments.any(
      (segment) =>
          segment == last ||
          (last.length >= minQueryLength && segment.startsWith(last)),
    );
    if (holds) ranked.add((docs[i].name.length, i, docs[i]));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final (_, _, doc) in ranked) doc];
}

/// Returns the restricted Damerau-Levenshtein distance of [a] to [b], or null
/// when it passes [limit]: two edits of adjacent characters count as one.
int? boundedDistance(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return null;
  var beforePrevious = List.filled(b.length + 1, 0);
  var previous = List.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final row = List.filled(b.length + 1, 0)..[0] = i;
    var rowMin = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var best = min(
        min(previous[j] + 1, row[j - 1] + 1),
        previous[j - 1] + cost,
      );
      if (i > 1 &&
          j > 1 &&
          a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
          a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        best = min(best, beforePrevious[j - 2] + 1);
      }
      row[j] = best;
      rowMin = min(rowMin, best);
    }
    if (rowMin > limit) return null;
    beforePrevious = previous;
    previous = row;
  }
  return previous[b.length] <= limit ? previous[b.length] : null;
}
