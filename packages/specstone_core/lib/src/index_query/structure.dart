import 'package:specstone_core/src/doc_model/records_root.dart';
import 'package:specstone_core/src/fault.dart';
import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/models/item_fact.dart';
import 'package:specstone_core/src/index_query/read_answer.dart';
import 'package:specstone_core/src/templates/template_fault.dart';

const _indent = '  ';

/// A section's key, its stored characters, and its items, as the tree prints
/// them.
final class _SectionSize {
  const new({required this.key, required this.chars, required this.items});

  final String key;
  final int chars;
  final List<ItemFact> items;
}

/// Returns the docs tree, or the union of the subtrees of every doc [targets]
/// address.
///
/// Without [targets] it holds each typed doc that has no parent, with its
/// subtree, then each folder of untyped docs. With some, each is resolved as
/// [DocIndex.resolve] does, each resolved doc that another resolved doc's
/// subtree already holds is left out, and the rest print in tree order. A
/// lone untyped target prints its one line with no folder line; among several
/// targets an untyped doc prints under its folder. [codeTarget], when given,
/// keeps a name to that code target's docs and the shared docs, and the tree
/// holds no other target's doc.
///
/// Throws an [IndexFault], or an [IndexFaults] holding one fault per target
/// that names no doc, in argument order; nothing prints then.
///
/// The tree holds no record, whether a subtree or the whole tree reaches it,
/// unless every doc [targets] resolve to is a record, as `implementation:login`
/// does; each status still reads from the records.
///
/// Each feature, story, and FR line holds its status in each code target, in
/// [DocIndex.targetNames] order, `<target>: <status>` joined by `, `, or its
/// one status alone with one target or with [codeTarget]; any other doc holds
/// the status it writes, or none.
///
/// When [targets] hold one name and it resolves to one typed doc, that doc's
/// line is followed by one line per section, its lead first when it holds
/// text, and, under each, one per item, each with the characters the index
/// stores for it, as `check` counts them in the doc as `format` lays it out;
/// the doc's JSON object gains `sections`. No doc is laid out or counted
/// again.
ReadAnswer answerStructure(
  DocIndex index, {
  List<String> targets = const [],
  String? codeTarget,
}) {
  index.checkCodeTarget(codeTarget);
  final names = {...targets}.toList();
  final resolved = names.isEmpty ? null : _resolveAll(index, names, codeTarget);
  final named = resolved == null
      ? index.docs
      : _inTreeOrder(index, _withoutNested(index, resolved, codeTarget));
  final namesRecords =
      resolved != null && resolved.isNotEmpty && resolved.every(_isRecord);
  final shown = [
    for (final doc in named)
      if (namesRecords || !_isRecord(doc)) doc,
  ];
  final sized = switch (resolved) {
    [final doc] when names.length == 1 && doc.isTyped => doc,
    _ => null,
  };
  final sizes = sized == null ? null : _sectionSizesOf(index, sized);
  final roots = [
    for (final doc in shown)
      if (doc.isTyped &&
          (names.isNotEmpty ||
              (index.parentOf(doc) == null && doc.inTarget(codeTarget))))
        doc,
  ];
  final folders = _untypedByFolder([
    for (final doc in shown)
      if (!doc.isTyped) doc,
  ]);
  final showsFolders = names.length != 1;

  final text = StringBuffer();
  for (final root in roots) {
    _writeTree(text, index, root, 0, codeTarget, root == sized ? sizes : null);
  }
  for (final MapEntry(key: folder, value: docs) in folders.entries) {
    if (showsFolders) text.writeln(folder);
    for (final doc in docs) {
      text.writeln(
        '${showsFolders ? _indent : ''}${_docLine(index, doc, codeTarget)}',
      );
    }
  }

  return ReadAnswer(
    text: text.toString(),
    json: {
      'docs': [
        for (final root in roots)
          _treeJson(index, root, codeTarget, root == sized ? sizes : null),
      ],
      'untyped': [
        for (final MapEntry(key: folder, value: docs) in folders.entries)
          {
            'folder': folder,
            'docs': [
              for (final doc in docs)
                docJsonWithStatuses(index, doc, codeTarget),
            ],
          },
      ],
    },
  );
}

bool _isRecord(IndexedDoc doc) => isRecordsDocPath(doc.docPath);

/// Returns [doc]'s line with each code target's status [index] computes.
String _docLine(DocIndex index, IndexedDoc doc, String? codeTarget) =>
    docLineWithStatus(index, doc, statusPartOf(index, doc, codeTarget));

/// Returns the docs every target of [targets] resolves to, each doc once.
///
/// Resolves every target before returning; a target that names no doc adds
/// its fault, and any fault is thrown with the rest, in argument order.
List<IndexedDoc> _resolveAll(
  DocIndex index,
  List<String> targets,
  String? codeTarget,
) {
  final resolved = <IndexedDoc>[];
  final faults = <SpecstoneFault>[];
  for (final target in targets) {
    try {
      resolved.addAll(
        index.resolve(
          target,
          codeTarget: codeTarget,
          suffix: SuffixUse.wholeDoc,
        ),
      );
    } on IndexFault catch (fault) {
      faults.add(fault);
    } on TemplateFault catch (fault) {
      faults.add(fault);
    }
  }
  return switch (faults) {
    [] => _distinct(resolved),
    [final fault] => throw fault,
    _ => throw IndexFaults(faults),
  };
}

List<IndexedDoc> _distinct(List<IndexedDoc> docs) => [
  ...{for (final doc in docs) doc.docPath: doc}.values,
];

/// Returns [docs] in the order of [DocIndex.docs].
List<IndexedDoc> _inTreeOrder(DocIndex index, List<IndexedDoc> docs) {
  final position = {for (final (i, doc) in index.docs.indexed) doc.docPath: i};
  return [...docs]
    ..sort((a, b) => position[a.docPath]!.compareTo(position[b.docPath]!));
}

/// Returns [resolved] less each doc the tree prints under another of them,
/// reading the children as [_childrenShown] does.
List<IndexedDoc> _withoutNested(
  DocIndex index,
  List<IndexedDoc> resolved,
  String? codeTarget,
) {
  final nested = {
    for (final doc in resolved)
      ..._shownBelow(index, doc, codeTarget).map((member) => member.docPath),
  };
  return [
    for (final doc in resolved)
      if (!nested.contains(doc.docPath)) doc,
  ];
}

/// Returns every doc the tree prints below [doc].
Iterable<IndexedDoc> _shownBelow(
  DocIndex index,
  IndexedDoc doc,
  String? codeTarget,
) sync* {
  for (final child in _childrenShown(index, doc, codeTarget)) {
    yield child;
    yield* _shownBelow(index, child, codeTarget);
  }
}

Map<String, List<IndexedDoc>> _untypedByFolder(List<IndexedDoc> docs) {
  final folders = <String, List<IndexedDoc>>{};
  for (final doc in docs) {
    final slash = doc.docPath.lastIndexOf('/');
    final folder = slash < 0 ? './' : doc.docPath.substring(0, slash + 1);
    (folders[folder] ??= []).add(doc);
  }
  return folders;
}

/// Returns the children of [doc] the tree holds: every child but a record, or,
/// with [codeTarget], the shared ones and that target's alone.
List<IndexedDoc> _childrenShown(
  DocIndex index,
  IndexedDoc doc,
  String? codeTarget,
) => [
  for (final child in index.childrenOf(doc))
    if (child.inTarget(codeTarget) && !_isRecord(child)) child,
];

void _writeTree(
  StringBuffer text,
  DocIndex index,
  IndexedDoc doc,
  int depth,
  String? codeTarget,
  List<_SectionSize>? sizes,
) {
  text.writeln('${_indent * depth}${_docLine(index, doc, codeTarget)}');
  for (final section in sizes ?? const <_SectionSize>[]) {
    text.writeln(
      '${_indent * (depth + 1)}${section.key} · ${section.chars} chars',
    );
    for (final item in section.items) {
      final label = item.id ?? 'line ${item.line}';
      text.writeln(
        '${_indent * (depth + 2)}$label · ${item.visibleChars} chars',
      );
    }
  }
  for (final child in _childrenShown(index, doc, codeTarget)) {
    _writeTree(text, index, child, depth + 1, codeTarget, null);
  }
}

Map<String, Object> _treeJson(
  DocIndex index,
  IndexedDoc doc,
  String? codeTarget,
  List<_SectionSize>? sizes,
) => {
  ...docJsonWithStatuses(index, doc, codeTarget),
  if (sizes != null)
    'sections': [
      for (final section in sizes)
        {
          'key': section.key,
          'chars': section.chars,
          'items': [
            for (final item in section.items)
              {'id': ?item.id, 'line': item.line, 'chars': item.visibleChars},
          ],
        },
    ],
  'children': [
    for (final child in _childrenShown(index, doc, codeTarget))
      _treeJson(index, child, codeTarget, null),
  ],
};

/// Returns the sections of [doc] as the index stores them: the lead first when
/// it holds text, then each section in file order, each with its items.
List<_SectionSize> _sectionSizesOf(DocIndex index, IndexedDoc doc) {
  final content = index.contentOf(doc);
  final facts = content.itemFacts;
  return [
    if (facts.lead case final lead?)
      _SectionSize(key: leadKey, chars: lead.chars, items: facts.leadItems),
    for (final (i, section) in content.sections.indexed)
      _SectionSize(
        key: section.key,
        chars: content.lineFacts.sectionCounts[i].chars,
        items: facts.sectionItems[i],
      ),
  ];
}
