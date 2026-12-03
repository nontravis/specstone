import 'dart:io';

import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/models/doc_address.dart';
import 'package:specstone_core/src/doc_model/records_root.dart'
    show isRecordsDocPath;
import 'package:specstone_core/src/doc_model/reference_grammar.dart';
import 'package:specstone_core/src/doc_model/run_line.dart'
    show specstoneCommand;
import 'package:specstone_core/src/index_query/close_names.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/index_store.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/models/cited_by.dart';
import 'package:specstone_core/src/index_query/models/cited_place.dart';
import 'package:specstone_core/src/index_query/models/indexed_item_words.dart';
import 'package:specstone_core/src/index_query/models/indexed_link.dart';
import 'package:specstone_core/src/index_query/parents.dart'
    show resolveParents;
import 'package:specstone_core/src/index_query/record_entries.dart';
import 'package:specstone_core/src/index_query/status_tree.dart';
import 'package:specstone_core/src/templates/code_point_order.dart';
import 'package:specstone_core/src/templates/code_target.dart' show twinNamesOf;
import 'package:specstone_core/src/templates/merged_doc_type.dart';
import 'package:specstone_core/src/templates/merged_set.dart';
import 'package:specstone_core/src/templates/models/record_status.dart';
import 'package:specstone_core/src/templates/template_fault.dart';

export 'package:specstone_core/src/index_query/indexed_doc.dart'
    show featureType, frType, storyType;

/// The docs root as a path from the project root begins.
const _docsPrefix = 'docs/';

/// What [DocIndex.resolve] does with a `#<section key>` or `@<hash>` left on a
/// name.
enum SuffixUse {
  /// Reads the doc before the suffix whole.
  wholeDoc,

  /// Refuses with `argument_invalid`.
  refuse,

  /// Refuses with `argument_invalid`, naming the suffix for a run line.
  refuseWithRun,
}

/// Returns `<doc type>:<name>` when [sameNamed], the count of docs of [doc]'s
/// type and name, is one, else the DocPath of [doc].
String docAddress(IndexedDoc doc, {required int sameNamed}) =>
    sameNamed == 1 && doc.docTypeId != null
    ? '${doc.docTypeId}:${doc.name}'
    : doc.docPath;

/// The docs of one read snapshot, with their names, parent tree, and links.
///
/// Every list it returns is in tree order.
final class DocIndex {
  new(
    this.set,
    this.docs,
    this._store,
    this._docPathOfFile, {
    required this.docsRoot,
    required this.projectRoot,
    List<String> targetNames = const [],
    Map<String, DocContent> plannedContents = const {},
    Map<String, DocContent>? loadedContents,
  }) : _plannedContents = plannedContents,
       _loadedContents = loadedContents ?? {},
       statusTree = StatusTree(set, docs, targetNames: targetNames),
       _byName = _groupBy(docs, (doc) => doc.name),
       _chainTypes = _chainTypeIds(set),
       targetNames = List.unmodifiable(targetNames);

  /// The merged doc types of the project.
  final MergedSet set;

  /// Every doc in tree order.
  final List<IndexedDoc> docs;

  /// The docs root on disk, which a file link's path is read under.
  final Directory docsRoot;

  /// The project root on disk, which a record's file link is read under.
  final Directory projectRoot;

  /// The config's target names, in config order; empty with one unnamed
  /// target.
  final List<String> targetNames;

  /// The targets a per-target doc's folder is read in: [targetNames] when it
  /// holds two or more, else none ([twinNamesOf]).
  List<String> get twinNames => twinNamesOf(targetNames);

  /// Whether the project names two or more code targets, so per-target docs
  /// sit in target folders and a shared doc's code paths count for no target.
  bool get hasTwins => twinNames.isNotEmpty;

  final IndexStore _store;

  /// The content of each planned doc ([withPlanned]) by DocPath, since the
  /// store holds no row for a doc no file holds yet.
  final Map<String, DocContent> _plannedContents;

  /// Returns the DocPath of the file a working-directory path names, or null.
  final String? Function(String path) _docPathOfFile;
  final Map<String, List<IndexedDoc>> _byName;
  final Set<String> _chainTypes;

  /// Each `/`-boundary end of a typed doc's Name, to the typed docs whose
  /// Name ends with it; an untyped doc and a Name's whole text stay out.
  late final Map<String, List<IndexedDoc>> _bySuffix = _suffixMap(docs);

  /// The store-free statuses and tree of [docs], which `check` reads too.
  final StatusTree statusTree;

  /// Returns the doc at [docPath], or null when none is indexed there.
  IndexedDoc? at(String docPath) => statusTree.at(docPath);

  /// Returns the docs of the doc type [typeId] named [name], in tree order.
  List<IndexedDoc> ofTypeNamed(String typeId, String name) =>
      statusTree.ofTypeNamed(typeId, name);

  /// Returns the doc [doc] nests under, or null for a root doc.
  IndexedDoc? parentOf(IndexedDoc doc) => statusTree.parentOf(doc);

  /// Returns the docs that nest directly under [doc].
  List<IndexedDoc> childrenOf(IndexedDoc doc) => statusTree.childrenOf(doc);

  /// Returns [doc] followed by every doc nested under it, parents first.
  List<IndexedDoc> subtreeOf(IndexedDoc doc) => statusTree.subtreeOf(doc);

  /// Returns [doc], then each parent up to the top doc.
  List<IndexedDoc> chainOf(IndexedDoc doc) {
    final chain = <IndexedDoc>[];
    for (var next = doc as IndexedDoc?; next != null; next = parentOf(next)) {
      chain.add(next);
    }
    return chain;
  }

  /// Returns every doc [address] names, read as a path first, then as a name.
  ///
  /// - A name: bare, `<doc type>:<name>`, or an untyped doc's DocPath.
  /// - A path, tried in order: a DocPath, `docs/` and a DocPath, a file path
  ///   from the working directory inside the docs root. `<doc type>:<path>`
  ///   keeps the doc only when it has that doc type.
  ///
  /// The path is read first: the whole text naming a doc wins, so a path may
  /// hold `#` or `@`. A `#<section key>` or an `@<hash>` left on text before
  /// it that names a doc is read by [suffix]: [SuffixUse.wholeDoc] reads the
  /// doc whole, so a read command answers for the doc; the others refuse, so
  /// a write never acts on a doc the caller meant to narrow.
  ///
  /// A name no doc carries reads as the one identity that ends with it at a
  /// `/` boundary, among one doc type's docs for `<doc type>:<suffix>`; an
  /// untyped doc takes no part.
  ///
  /// [codeTarget], when given, must be one of [targetNames] and keeps a name
  /// to that target's docs and the shared docs; a path names its doc
  /// whatever target.
  ///
  /// [fromWorkingDirectory] false skips the file path read from the working
  /// directory, for text a doc holds, which is never relative to where the
  /// CLI runs.
  ///
  /// Throws an [IndexFault] for a code target [targetNames] holds none of
  /// (`argument_invalid`) or an empty one (`argument_missing`), and
  /// `argument_invalid` for such a suffix under a refusing [suffix], with
  /// [IndexFault.refusedSuffix] set under [SuffixUse.refuseWithRun], and for a
  /// name that 2 or more identities end with; a [TemplateFault] for a doc type
  /// id the set lacks and an [IndexFault] `doc_not_found` when no doc carries
  /// or ends with the name.
  List<IndexedDoc> resolve(
    String address, {
    String? codeTarget,
    SuffixUse suffix = SuffixUse.refuse,
    bool fromWorkingDirectory = true,
  }) {
    checkCodeTarget(codeTarget);
    if (_atPath(address, fromWorkingDirectory) case final doc?) return [doc];
    final docPart = _beforeSuffix(address);
    if (docPart == null) return _named(address, codeTarget);
    // Throws the not-found fault when the text before the suffix names no doc.
    final docs = switch (_atPath(docPart, fromWorkingDirectory)) {
      final doc? => [doc],
      _ => _named(
        docPart,
        codeTarget,
        refusesSuffix: suffix != SuffixUse.wholeDoc,
      ),
    };
    if (suffix == SuffixUse.wholeDoc) return docs;
    throw IndexFault(
      IndexFaultCode.argumentInvalid,
      '$address: this command takes no #<section key> or @<hash>',
      refusedSuffix: suffix == SuffixUse.refuseWithRun
          ? address.substring(docPart.length)
          : null,
    );
  }

  /// Returns [address] less a trailing `@<hash>`, unless the whole text names
  /// a doc as a path.
  ///
  /// `get` reads a copied `@<hash>` as the doc as it is now.
  String withoutBase(String address) {
    if (_atPath(address) != null) return address;
    return readBaseSuffix(address)?.rest ?? address;
  }

  /// Returns this index with [planned] docs, which a write creates but no file
  /// holds yet, after its own, so [resolve] names them by the same rules.
  ///
  /// One list gives one index, built once; an empty list gives this index.
  /// [contents] gives [contentOf] each planned doc's content by DocPath.
  DocIndex withPlanned(
    List<IndexedDoc> planned, {
    Map<String, DocContent> contents = const {},
  }) {
    if (planned.isEmpty) return this;
    return _plannedViews[planned] ??= DocIndex(
      set,
      [...docs, ...planned],
      _store,
      _docPathOfFile,
      docsRoot: docsRoot,
      projectRoot: projectRoot,
      targetNames: targetNames,
      plannedContents: contents,
    );
  }

  final _plannedViews = Expando<DocIndex>();

  /// Returns this index as a write leaves it: each of [written] replaces the
  /// doc at its DocPath or joins the docs, and each DocPath of [removed]
  /// leaves them.
  ///
  /// The docs keep tree order and their parents; a write that adds or removes
  /// a DocPath reads both again from the paths. [contents] gives [contentOf]
  /// each written doc's content by DocPath. Built once per write; an empty
  /// write gives this index.
  DocIndex withWritten(
    List<IndexedDoc> written, {
    Map<String, DocContent> contents = const {},
    Set<String> removed = const {},
  }) {
    if (written.isEmpty && removed.isEmpty) return this;
    final byPath = {for (final doc in written) doc.docPath: doc};
    final reshapes =
        removed.isNotEmpty || written.any((doc) => at(doc.docPath) == null);
    return DocIndex(
      set,
      reshapes
          ? _reshaped(byPath, removed)
          : [
              for (final doc in docs)
                if (byPath[doc.docPath] case final next?)
                  _withParent(next, doc.parentPath)
                else
                  doc,
            ],
      _store,
      _docPathOfFile,
      docsRoot: docsRoot,
      projectRoot: projectRoot,
      targetNames: targetNames,
      plannedContents: {..._plannedContents, ...contents},
      // A written doc's planned content wins over its loaded one.
      loadedContents: _loadedContents,
    );
  }

  /// Returns the docs with [byPath] in and [removed] out, in tree order, each
  /// under the parent its path gives it.
  List<IndexedDoc> _reshaped(
    Map<String, IndexedDoc> byPath,
    Set<String> removed,
  ) {
    final kept = [
      for (final doc in docs)
        if (!removed.contains(doc.docPath) && !byPath.containsKey(doc.docPath))
          doc,
      ...byPath.values,
    ];
    final order = _TreeOrder(DocTypeMatcher(set, targetNames: targetNames));
    kept.sort((a, b) => order.compare(a.docPath, b.docPath));
    final parents = resolveParents(kept, set).parents;
    return [
      for (final doc in kept)
        if (doc.parentPath == parents[doc.docPath])
          doc
        else
          _withParent(doc, parents[doc.docPath]),
    ];
  }

  /// Returns [docPaths] in the order a walk of the tree lists them.
  List<String> inTreeOrder(Iterable<String> docPaths) {
    final order = _TreeOrder(DocTypeMatcher(set, targetNames: targetNames));
    return [...docPaths]..sort(order.compare);
  }

  /// Throws for [codeTarget], unless [targetNames] holds it or it is null.
  ///
  /// An empty [codeTarget], a `--target` given no value, is `argument_missing`;
  /// any other name [targetNames] lacks is `argument_invalid`. Both messages
  /// name the targets.
  void checkCodeTarget(String? codeTarget) {
    if (codeTarget == null || targetNames.contains(codeTarget)) return;
    final held = targetNames.join(', ');
    final known = held.isEmpty
        ? 'this project names no code target'
        : 'the code targets are $held';
    throw IndexFault(
      codeTarget.isEmpty
          ? IndexFaultCode.argumentMissing
          : IndexFaultCode.argumentInvalid,
      codeTarget.isEmpty
          ? '--target needs a code target name: $known'
          : '--target $codeTarget: $known',
    );
  }

  /// Returns the shortest address that picks only [doc]: `<doc type>:<name>`
  /// when that names one doc, else its DocPath.
  String addressOf(IndexedDoc doc) => docAddress(
    doc,
    sameNamed: doc.docTypeId == null
        ? 0
        : statusTree.ofTypeNamed(doc.docTypeId!, doc.name).length,
  );

  /// Splits [address] into a [DocAddress]: the text that names docs and its
  /// `#<section key>`.
  ///
  /// The whole text is read as a path first, as [resolve] reads it: one that
  /// names a doc has no section key, even when it holds `#`.
  DocAddress splitAddress(String address) {
    if (_atPath(address) != null) {
      return DocAddress(body: address, sectionKey: null);
    }
    return readDocAddress(address);
  }

  /// The text of [address] before its `#<section key>` or `@<hash>`; null
  /// when it carries neither.
  String? _beforeSuffix(String address) {
    final read = readDocAddress(address);
    if (read.sectionKey != null) return read.docPart;
    return readBaseSuffix(address)?.rest;
  }

  List<IndexedDoc> _named(
    String address,
    String? codeTarget, {
    bool refusesSuffix = false,
  }) {
    final read = readDocAddress(address);
    final typeId = read.typeId;
    if (typeId == null) {
      return _namedOf(_byName[read.body], codeTarget) ??
          _bySuffixEnd(read.body, null, codeTarget) ??
          _notFound(
            'no doc carries the name ${read.body}',
            missOf(
              address,
              codeTarget: codeTarget,
              refusesSuffix: refusesSuffix,
            ),
          );
    }
    if (set.lookup(typeId) == null) {
      throw TemplateFault(
        FaultCode.docTypeUnknown,
        'Could not find a doc type named "$typeId".',
      );
    }
    final typed = statusTree.ofTypeNamed(typeId, read.body);
    return _namedOf(typed.isEmpty ? null : typed, codeTarget) ??
        _bySuffixEnd(read.body, typeId, codeTarget) ??
        _notFound(
          'no $typeId doc carries the name ${read.body}',
          missOf(
            address,
            typeId: typeId,
            codeTarget: codeTarget,
            refusesSuffix: refusesSuffix,
          ),
        );
  }

  /// Returns the miss of [given], a name that resolved to no doc, of doc
  /// type [typeId] when given, under [codeTarget] when given.
  ///
  /// [given] is the name as typed. The close docs are read when the miss is
  /// first asked for them: a caught miss costs nothing.
  NameMiss missOf(
    String given, {
    String? typeId,
    String? codeTarget,
    bool refusesSuffix = false,
  }) {
    final body = readDocAddress(given).body;
    final tail = lastSegmentOf(normalizedName(body));
    final words = switch (typeId) {
      final typeId? => ['list', typeId],
      _ when tail.runes.length >= minQueryLength => ['search', tail],
      _ => ['structure'],
    };
    return NameMiss(
      given: given,
      refusesSuffix: refusesSuffix,
      fallback: specstoneCommand([
        ...words,
        if (codeTarget != null) ...['--target', codeTarget],
      ]),
      closeAddresses: () => [
        for (final doc in closeDocs(
          [
            for (final doc in docs)
              if (doc.inTarget(codeTarget)) doc,
          ],
          body,
          typeId: typeId,
          docPathOfFile: _docPathOfFile,
        ))
          addressOf(doc),
      ],
    );
  }

  /// Returns the docs that carry the one identity [suffix] ends at a `/`
  /// boundary, of [typeId] when given; null when none or [codeTarget] keeps
  /// none of them.
  List<IndexedDoc>? _bySuffixEnd(
    String suffix,
    String? typeId,
    String? codeTarget,
  ) {
    final ending = [
      for (final doc in _bySuffix[suffix] ?? const <IndexedDoc>[])
        if (typeId == null || doc.docTypeId == typeId) doc,
    ];
    final names = {for (final doc in ending) doc.name}.toList();
    if (names.length > 1) {
      final listed = [for (final doc in ending) addressOf(doc)];
      throw IndexFault(
        IndexFaultCode.argumentInvalid,
        '${typeId == null ? '' : '$typeId:'}$suffix ends ${names.length} '
        'names: ${listed.join(', ')}',
      );
    }
    if (names.isEmpty) return null;
    final carrying = typeId == null
        ? _byName[names.single]
        : statusTree.ofTypeNamed(typeId, names.single);
    return _namedOf(carrying, codeTarget);
  }

  /// Returns [docs] with a null [codeTarget]; null or empty [docs] under a
  /// code target, so a name never crosses targets.
  List<IndexedDoc>? _namedOf(List<IndexedDoc>? docs, String? codeTarget) {
    if (docs == null || codeTarget == null) return docs;
    if (docs.every((doc) => doc.target != null && doc.target != codeTarget)) {
      return null;
    }
    return [
      for (final doc in docs)
        if (doc.inTarget(codeTarget)) doc,
    ];
  }

  /// Returns the doc [address] names as a path, or null when none.
  ///
  /// The whole text is tried as a path too: `c:/docs/x.md` reads as the doc
  /// type id `c`.
  IndexedDoc? _atPath(String address, [bool fromWorkingDirectory = true]) {
    final read = readDocAddress(address);
    final typeId = read.typeId;
    if (typeId != null) {
      final typed = _docAtPath(read.body, fromWorkingDirectory);
      if (typed != null && typed.docTypeId == typeId) return typed;
    }
    return _docAtPath(address, fromWorkingDirectory);
  }

  IndexedDoc? _docAtPath(String path, bool fromWorkingDirectory) {
    if (at(path) case final doc?) return doc;
    if (path.startsWith(_docsPrefix)) {
      if (at(path.substring(_docsPrefix.length)) case final doc?) {
        return doc;
      }
    }
    if (!fromWorkingDirectory) return null;
    final docPath = _docPathOfFile(path);
    return docPath == null ? null : at(docPath);
  }

  /// Returns the subtrees of every doc [name] addresses, each doc once.
  ///
  /// [codeTarget], when given, keeps [name] to that target's docs and the
  /// shared docs, as [resolve] does; a subtree member of another target
  /// stays out, since a resolved shared doc's subtree holds one tree per
  /// target.
  List<IndexedDoc> under(
    String name, {
    String? codeTarget,
    SuffixUse suffix = SuffixUse.refuse,
  }) {
    final paths = {
      for (final doc in resolve(name, codeTarget: codeTarget, suffix: suffix))
        for (final member in subtreeOf(doc))
          if (member.inTarget(codeTarget)) member.docPath,
    };
    return [
      for (final doc in docs)
        if (paths.contains(doc.docPath)) doc,
    ];
  }

  /// Returns the status of [doc] in [codeTarget] ([StatusTree.statusOf]).
  String? statusOf(IndexedDoc doc, {String? codeTarget}) =>
      statusTree.statusOf(doc, codeTarget: codeTarget);

  /// Returns the status of the story or FR [item] in [codeTarget]
  /// ([StatusTree.itemStatus]).
  RecordStatus itemStatus(IndexedDoc item, {String? codeTarget}) =>
      statusTree.itemStatus(item, codeTarget: codeTarget);

  /// Returns the name of the skip that covers [item] in [codeTarget] apart
  /// from its own entry ([StatusTree.coveringSkipOf]).
  String? coveringSkipOf(IndexedDoc item, {String? codeTarget}) =>
      statusTree.coveringSkipOf(item, codeTarget: codeTarget);

  /// Returns the record entry of [item] in [codeTarget]
  /// ([StatusTree.recordEntryOf]).
  RecordEntry? recordEntryOf(IndexedDoc item, {String? codeTarget}) =>
      statusTree.recordEntryOf(item, codeTarget: codeTarget);

  /// Whether the doc type [docTypeId] sits on the parent chain of a query.
  bool isChainType(String docTypeId) => _chainTypes.contains(docTypeId);

  /// Whether [doc] is typed with a ChainType.
  bool isChainDoc(IndexedDoc doc) {
    final typeId = doc.docTypeId;
    return typeId != null && isChainType(typeId);
  }

  /// Returns the doc type of [doc], or null when it is untyped.
  MergedDocType? typeOf(IndexedDoc doc) {
    final typeId = doc.docTypeId;
    return typeId == null ? null : set.lookup(typeId);
  }

  /// Returns the text and structure of [doc], loaded from the store once per
  /// index, since an index reads one snapshot.
  DocContent contentOf(IndexedDoc doc) =>
      _plannedContents[doc.docPath] ??
      _loadedContents.putIfAbsent(
        doc.docPath,
        () => _store.loadContent(doc.docPath),
      );

  /// The content each [contentOf] call loaded from the store, by DocPath; an
  /// index [withWritten] derives shares it, since both read the one store.
  final Map<String, DocContent> _loadedContents;

  /// Returns the cited-by lines the index stored when it last wrote a doc, by
  /// the place each cites.
  Map<CitedPlace, List<CitedBy>> citedLines() => _store.loadCitedBy();

  /// Returns the normalized words of every item of a rule-bearing section,
  /// by docPath and then item order.
  Iterable<IndexedItemWords> ruleItemWords() => _store.ruleItemWords();

  /// Returns the rows of the full-text index that match [matchExpression].
  ///
  /// Throws [StateError] when a doc's search rows lag its text: open the
  /// session with its search rows filled (`fillSearchRows` of `ReadSession`).
  List<SearchRow> search(String matchExpression) {
    if (_store.searchRowsLag) {
      throw StateError('the session was opened without its search rows');
    }
    return _store.search(matchExpression);
  }

  /// Returns the docs whose text holds [needle], case-sensitive, each planned
  /// doc read from its planned text, as [contentOf] reads it.
  List<IndexedDoc> holding(String needle) {
    final paths = _store.docPathsHolding(needle).toSet();
    bool holds(IndexedDoc doc) => switch (_plannedContents[doc.docPath]) {
      final planned? => planned.text.contains(needle),
      null => paths.contains(doc.docPath),
    };
    return [
      for (final doc in docs)
        if (holds(doc)) doc,
    ];
  }

  /// Returns every link the index stores, in one read of its links table.
  List<IndexedLink> links() => _store.loadLinks();

  /// Returns the docs [doc] links to.
  List<IndexedDoc> linkedFrom(IndexedDoc doc) =>
      _linked((link) => link.source == doc.docPath, (link) => link.target);

  /// Returns the docs that link to [doc].
  List<IndexedDoc> linkingTo(IndexedDoc doc) =>
      _linked((link) => link.target == doc.docPath, (link) => link.source);

  List<IndexedDoc> _linked(
    bool Function(IndexedLink link) keep,
    String Function(IndexedLink link) end,
  ) {
    final paths = {
      for (final link in _store.loadLinks())
        if (keep(link)) end(link),
    };
    return [
      for (final doc in docs)
        if (paths.contains(doc.docPath)) doc,
    ];
  }
}

Never _notFound(String message, NameMiss miss) =>
    throw IndexFault(IndexFaultCode.docNotFound, message, misses: [miss]);

/// Returns [doc] nested under [parentPath].
IndexedDoc _withParent(IndexedDoc doc, String? parentPath) => IndexedDoc(
  docPath: doc.docPath,
  docTypeId: doc.docTypeId,
  name: doc.name,
  target: doc.target,
  parentPath: parentPath,
  title: doc.title,
  frontmatter: doc.frontmatter,
  tokens: doc.tokens,
  formatted: doc.formatted,
  approvalHash: doc.approvalHash,
  order: doc.order,
  warnings: doc.warnings,
  matrixLines: doc.matrixLines,
);

/// The order a walk of the docs root, then the records root, lists DocPaths.
///
/// Inside one folder the files come before the subfolders; in each group the
/// entries no `{nn}` pattern numbers come first, by name in code point order,
/// then the numbered ones by number, ties by name.
final class _TreeOrder {
  new(this._matcher);

  final DocTypeMatcher _matcher;
  final _keys = <String, List<_Segment>>{};

  int compare(String a, String b) {
    final byRoot = _rootRank(a).compareTo(_rootRank(b));
    if (byRoot != 0) return byRoot;
    final left = _keyOf(a);
    final right = _keyOf(b);
    for (var i = 0; i < left.length && i < right.length; i++) {
      final order = left[i].compareTo(right[i]);
      if (order != 0) return order;
    }
    return left.length.compareTo(right.length);
  }

  static int _rootRank(String docPath) => isRecordsDocPath(docPath) ? 1 : 0;

  List<_Segment> _keyOf(String docPath) => _keys.putIfAbsent(docPath, () {
    final segments = docPath.split('/');
    return [
      for (var i = 0; i < segments.length; i++)
        _Segment(
          segments[i],
          isFile: i == segments.length - 1,
          number: _matcher.entryNumber(segments.sublist(0, i + 1)),
        ),
    ];
  });
}

/// One segment of a DocPath as the tree walk orders it.
final class _Segment {
  const new(this.name, {required this.isFile, required this.number});

  final String name;
  final bool isFile;
  final int? number;

  int compareTo(_Segment other) {
    if (name == other.name) return 0;
    if (isFile != other.isFile) return isFile ? -1 : 1;
    final left = number;
    final right = other.number;
    if ((left == null) != (right == null)) return left == null ? -1 : 1;
    if (left != null && right != null && left != right) {
      return left.compareTo(right);
    }
    return compareCodePoints(name, other.name);
  }
}

Map<String, List<IndexedDoc>> _groupBy(
  List<IndexedDoc> docs,
  String Function(IndexedDoc doc) key,
) {
  final groups = <String, List<IndexedDoc>>{};
  for (final doc in docs) {
    (groups[key(doc)] ??= []).add(doc);
  }
  return _unmodifiable(groups);
}

/// Returns the typed docs of [docs] by each `/`-boundary end of their Names.
Map<String, List<IndexedDoc>> _suffixMap(List<IndexedDoc> docs) {
  final groups = <String, List<IndexedDoc>>{};
  for (final doc in docs) {
    if (doc.docTypeId == null) continue;
    var slash = doc.name.indexOf('/');
    while (slash >= 0) {
      (groups[doc.name.substring(slash + 1)] ??= []).add(doc);
      slash = doc.name.indexOf('/', slash + 1);
    }
  }
  return groups;
}

/// Returns [groups] with each list unmodifiable, so no caller can sort the
/// index's own lists in place.
Map<String, List<IndexedDoc>> _unmodifiable(
  Map<String, List<IndexedDoc>> groups,
) => {
  for (final MapEntry(:key, :value) in groups.entries)
    key: List.unmodifiable(value),
};

/// Returns the ids of the chain types: a doc type with a child doc type,
/// or one whose parent has no child doc type with children of its own.
Set<String> _chainTypeIds(MergedSet set) {
  final parents = {for (final type in set.docTypes) ?type.parent};
  bool hasChildren(String id) => parents.contains(id);
  return {
    for (final type in set.docTypes)
      if (hasChildren(type.id) ||
          switch (type.parent) {
            final parent? => !set.docTypes.any(
              (sibling) => sibling.parent == parent && hasChildren(sibling.id),
            ),
            null => false,
          })
        type.id,
  };
}
