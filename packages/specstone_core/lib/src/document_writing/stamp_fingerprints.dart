import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/code_rules.dart'
    show ownerTargetOf;
import 'package:specstone_core/src/consistency_check/exact_case_path.dart'
    show ExactCasePaths;
import 'package:specstone_core/src/consistency_check/fingerprint.dart'
    show fingerprintOf;
import 'package:specstone_core/src/consistency_check/tracked_links.dart'
    show trackedBlockTextOf, trackedEntriesOf, trackedLinksOf;
import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/doc_model/doc_splice.dart'
    show isFingerprint, withKeyBlock;
import 'package:specstone_core/src/doc_model/doc_type_matcher.dart';
import 'package:specstone_core/src/doc_model/list_block_writer.dart';
import 'package:specstone_core/src/doc_model/reference_grammar.dart'
    show linkIdentityOf;
import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:specstone_core/src/document_writing/code_judge.dart';
import 'package:specstone_core/src/document_writing/set_doc.dart'
    show markDraft, readLocked;
import 'package:specstone_core/src/document_writing/stamp_fault.dart';
import 'package:specstone_core/src/document_writing/sync_record_lines.dart'
    show withRowsStamped;
import 'package:specstone_core/src/document_writing/write_fault.dart';
import 'package:specstone_core/src/document_writing/write_session.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/matrix_rows.dart'
    show matrixLinesIn;
import 'package:specstone_core/src/index_query/models/matrix_line.dart'
    show MatrixRow;
import 'package:specstone_core/src/index_query/override_chain.dart'
    show carriesOverrides;
import 'package:specstone_core/src/index_query/read_answer.dart';
import 'package:specstone_core/src/rendering/models/line_ending.dart';
import 'package:specstone_core/src/templates/code_link_entry.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart'
    show MergedDocType, verificationMatrixKey;
import 'package:yaml/yaml.dart' show YamlList, loadYaml;

const _pairMark = '=';
const _addressExample = 'architecture:login';
const _waitingHeader = 'Waiting:';
const _stampExample = '--stamp <entry>=<fingerprint>';
const _overridesKey = 'overrides';

// MARK: - Request

/// One `--stamp` argument: an entry and the code fingerprint judged for it.
final class StampPair {
  const new({required this.entry, required this.fingerprint});

  /// The entry's text before its fingerprint, as the doc holds it, or the
  /// label of a link the doc tracks.
  final String entry;

  /// The 12 lowercase hex characters the Agent judged.
  final String fingerprint;
}

/// The checked arguments of one `set --stamp` call.
final class StampRequest {
  const new({required this.address, required this.stamps, this.codeTarget});

  /// Reads the arguments of `set --stamp`.
  ///
  /// Each of [stampArgs] splits on its last `=`, since an entry may hold `:`
  /// and `=` and a fingerprint never does. [codeTarget] keeps the doc's name
  /// to that code target's docs and the shared docs.
  /// Throws [IndexFault] `argument_missing` for a missing [address] and
  /// `argument_invalid` for an argument with no `=` or a fingerprint that is
  /// not 12 lowercase hex characters, and `argument_missing` for no
  /// [stampArgs].
  static StampRequest parse(
    String? address,
    List<String> stampArgs, {
    String? codeTarget,
  }) {
    if (address == null) {
      throw missingArgument('set', 'a doc address', _addressExample);
    }
    if (stampArgs.isEmpty) {
      throw missingArgument('set', '--stamp', _stampExample);
    }
    return StampRequest(
      address: address,
      stamps: [for (final argument in stampArgs) _pairOf(argument)],
      codeTarget: codeTarget,
    );
  }

  /// The doc as `<type>:<name>`.
  final String address;

  /// The stamps in the order the call gave them.
  final List<StampPair> stamps;

  /// The code target [address] is kept to; null keeps every target.
  final String? codeTarget;
}

StampPair _pairOf(String argument) {
  final at = argument.lastIndexOf(_pairMark);
  final fingerprint = at < 0 ? null : argument.substring(at + 1);
  if (fingerprint == null || !isFingerprint(fingerprint)) {
    throw IndexFault(
      IndexFaultCode.argumentInvalid,
      '--stamp takes <entry>=<fingerprint>, 12 lowercase hex characters '
      'after the last =; got "$argument"',
    );
  }
  return StampPair(entry: argument.substring(0, at), fingerprint: fingerprint);
}

// MARK: - Answer

/// Ends each entry of a doc that [request] names with its judged
/// fingerprint, in one write, and prints how many were stamped.
///
/// An entry is matched whole against the doc's `covers`-like fields and its
/// record `implements` field, whatever its item's status or wait; else by
/// the label of a link the doc tracks, as `check` prints it: a `confirmed`
/// or `overrides` entry, added when the link has none and then marking the
/// doc a draft, or a record's matrix row, ending in the fingerprint with the
/// draft flag kept. A row of a draft FR waits for it: nothing is written for
/// that row, and the reply lists it under `Waiting:`. Every stamp is judged
/// before any write, so a refused call writes nothing. Every other byte of
/// the doc is kept. The json holds one `docs` element: name, docType, path,
/// and the stamped entries, and a `waiting` list when a row waits.
/// Throws [StampFault] holding each refused entry, [IndexFault] for the doc,
/// and [WriteFault] `migrate_pending`.
ReadAnswer answerStamp(WriteSession session, StampRequest request) {
  final doc = session.target(request.address, codeTarget: request.codeTarget);
  final docType =
      session.index.typeOf(doc) ??
      (throw StateError('${doc.docPath} is typed but its type is gone'));
  final address = session.index.addressOf(doc);
  final code = CodeJudge(
    session,
    ownerTargetOf(doc, session.project.targets),
    ExactCasePaths(),
  );
  return session.locked(() {
    final locked = readLocked(session, doc, MatchedDocType(docType));
    final fields = stampFieldsOf(locked.lfText, stampableFieldsOf(docType));
    late final tracked = _trackedOf(session.checkContext(), doc, docType);
    final refusals = <StampRefusal>[];
    final links = <_Stamp>[];
    final waiting = <String, String>{};
    for (final pair in request.stamps) {
      if (_holdsEntry(fields, pair)) {
        refusals.addAll(_stamp(pair, fields, code));
      } else if (_linkNamed(tracked, pair.entry) case final link?) {
        final refusal = link.refusalOf(pair, locked.lfText);
        if (refusal != null) {
          refusals.add(refusal);
        } else if (link.draft case final draft?) {
          waiting[pair.entry] = session.index.addressOf(draft);
        } else {
          links.add(_Stamp(link, pair.fingerprint));
        }
      } else {
        refusals.add(_unknown(pair, address));
      }
    }
    if (refusals.isNotEmpty) {
      throw StampFault(
        refusals,
        run: [
          if (refusals.any((r) => r.code == WriteFaultCode.stampStale))
            specstoneCommand(['check', address]),
        ],
      );
    }
    final text = _withLinksStamped(
      withStampedFields(
        _withRowsStamped(locked.lfText, docType, links),
        fields,
      ),
      docType,
      links,
    );
    if (text != locked.lfText) {
      session.writeDoc(
        doc.docPath,
        text,
        LineEnding.of(locked.parsed.content.text),
      );
    }
    final stamped = {
      for (final pair in request.stamps)
        if (!waiting.containsKey(pair.entry)) pair.entry,
    }.toList();
    final waits = [
      for (final MapEntry(:key, :value) in waiting.entries)
        '$key · waits for $value',
    ];
    final waitingText = waits.isEmpty
        ? ''
        : '$_waitingHeader\n${waits.map((line) => '$line\n').join()}';
    return ReadAnswer(
      text: '$address: ${stamped.length} stamped\n$waitingText',
      json: {
        'docs': [
          {
            'name': doc.name,
            'docType': docType.id,
            'path': doc.docPath,
            'stamped': stamped,
          },
        ],
        if (waits.isNotEmpty) 'waiting': waits,
      },
    );
  });
}

StampRefusal _unknown(StampPair pair, String address) => StampRefusal(
  entry: pair.entry,
  code: WriteFaultCode.stampEntryUnknown,
  message: 'no entry of $address reads ${pair.entry}',
);

// MARK: - Fields

bool _holdsEntry(List<StampField> fields, StampPair pair) => fields.any(
  (field) => field.entries.any(
    (entry) => entry is String && CodeLinkEntry(entry).pointer == pair.entry,
  ),
);

/// Stamps each entry of [fields] that [pair] names whole and returns the
/// refusal of each that cannot take it.
List<StampRefusal> _stamp(
  StampPair pair,
  List<StampField> fields,
  CodeJudge code,
) {
  final refusals = <StampRefusal>[];
  for (final field in fields) {
    for (final (at, value) in field.entries.indexed) {
      if (value is! String || CodeLinkEntry(value).pointer != pair.entry) {
        continue;
      }
      final refusal = code.refusalOf(field, pair.entry, pair.fingerprint);
      if (refusal != null) {
        refusals.add(refusal);
        continue;
      }
      field.entries[at] = codeLinkEntryOf(pair.entry, pair.fingerprint);
      field.isStamped = true;
    }
  }
  return refusals;
}

// MARK: - Tracked links

/// A link of the doc as `check` judges it, with the fingerprint of its block
/// now.
final class _Tracked {
  const new({
    required this.label,
    required this.entryKey,
    required this.current,
    this.draft,
  });

  /// The label `check` prints for the link.
  final String label;

  /// `confirmed`, `overrides`, or `verification_matrix` for a row.
  final String entryKey;

  /// The Fingerprint of the upstream block now.
  final String current;

  /// The pending draft FR a row waits for; null for any other link.
  final IndexedDoc? draft;

  bool get isRow => entryKey == verificationMatrixKey;

  /// Whether [entry] names this link: a row by its exact label, any other
  /// link by its identity, so `S02` names `S2`.
  bool names(String entry) =>
      isRow ? entry == label : linkIdentityOf(entry) == linkIdentityOf(label);

  /// Returns the refusal of [pair], null when it records the block as it
  /// stands and the field it lands in, read from [lfText], is a list.
  StampRefusal? refusalOf(StampPair pair, String lfText) {
    if (pair.fingerprint != current) {
      return StampRefusal(
        entry: pair.entry,
        code: WriteFaultCode.stampStale,
        message:
            '${pair.entry} changed after ${pair.fingerprint}; '
            'judge it again',
      );
    }
    final problem = isRow ? null : _listOf(lfText, entryKey).problem;
    if (problem == null) return null;
    return StampRefusal(
      entry: pair.entry,
      code: WriteFaultCode.stampEntryUnresolved,
      message: '${pair.entry} does not resolve: $entryKey $problem',
    );
  }
}

/// A tracked link and the fingerprint [fingerprint] a call records for it.
final class _Stamp {
  const new(this.link, this.fingerprint);

  final _Tracked link;
  final String fingerprint;
}

/// The list a frontmatter field holds: its block on disk and its entries.
final class _EntryList {
  const new(this.block, this.entries, this.problem);

  final KeyBlock? block;
  final List<Object?> entries;

  /// What keeps the field from being written as a list, null when it is
  /// absent or a list.
  final String? problem;
}

_EntryList _listOf(String lfText, String key) {
  final block = (Doc.parse(lfText).frontmatter ?? const <KeyBlock>[])
      .where((block) => block.name == key)
      .firstOrNull;
  if (block == null) return const _EntryList(null, [], null);
  final entries = listEntriesOf(block);
  return _EntryList(
    block,
    entries ?? const [],
    entries == null
        ? 'is not valid YAML'
        : _isSingleValue(block)
        ? 'is a single value, not a list'
        : null,
  );
}

// listEntriesOf reads a lone value as a one-entry list; a stamp must not.
bool _isSingleValue(KeyBlock block) =>
    switch (loadYaml(block.indentedValueText)) {
      null || YamlList() => false,
      _ => true,
    };

// Reads the links `check` judges for [doc], so a label `check` prints is a
// label a stamp takes. A link with no upstream block, or in a field the type
// lacks, has no fingerprint to judge and is not listed.
List<_Tracked> _trackedOf(
  CheckContext context,
  IndexedDoc doc,
  MergedDocType type,
) => [
  for (final link in trackedLinksOf(context, doc))
    if (link.fingerprint case final current?)
      if (link.entryKey == _overridesKey
          ? carriesOverrides(type)
          : context.typeHoldsField(type, link.entryKey))
        _Tracked(label: link.label, entryKey: link.entryKey, current: current),
  for (final entry in trackedEntriesOf(context, doc))
    if (entry.entryKey == verificationMatrixKey)
      if (trackedBlockTextOf(context, entry.block) case final text?)
        _Tracked(
          label: entry.label,
          entryKey: entry.entryKey,
          current: fingerprintOf(text),
          draft: switch (context.index.at(entry.block.upstream)) {
            final fr? when fr.isDraft => fr,
            _ => null,
          },
        ),
];

_Tracked? _linkNamed(List<_Tracked> links, String entry) =>
    links.where((link) => link.names(entry)).firstOrNull;

// MARK: - Link writes

/// Returns [lfText] with each row of [stamps] ending in its fingerprint.
String _withRowsStamped(
  String lfText,
  MergedDocType docType,
  List<_Stamp> stamps,
) {
  var text = lfText;
  for (final stamp in stamps.where((stamp) => stamp.link.isRow)) {
    final rows = [
      for (final line in matrixLinesIn(text, docType))
        if (line is MatrixRow && line.label == stamp.link.label) line,
    ];
    text = withRowsStamped(text, rows, stamp.fingerprint);
  }
  return text;
}

/// Returns [lfText] with each `confirmed` and `overrides` entry of [stamps]
/// replaced in place, or added at the end of its list, and the doc marked a
/// draft; [lfText] as it is when [stamps] holds no such entry.
String _withLinksStamped(
  String lfText,
  MergedDocType docType,
  List<_Stamp> stamps,
) {
  final entries = [
    for (final stamp in stamps)
      if (!stamp.link.isRow) stamp,
  ];
  if (entries.isEmpty) return lfText;
  var text = lfText;
  for (final key in {for (final stamp in entries) stamp.link.entryKey}) {
    final held = _listOf(text, key);
    final values = [...held.entries];
    for (final stamp in entries.where((stamp) => stamp.link.entryKey == key)) {
      _record(values, stamp);
    }
    text = withKeyBlock(
      text,
      key,
      listBlockOf(key, values, onDisk: held.block),
      fieldOrder: [for (final field in docType.fields) field.id],
    );
  }
  return markDraft(text, docType);
}

// Whether [value] is a well-formed `<label> <12 hex>` entry naming [label], the
// entry `check` reads for the link.
bool _isEntryOf(String value, String label) {
  final space = value.indexOf(' ');
  return space > 0 &&
      isFingerprint(value.substring(space + 1)) &&
      linkIdentityOf(value.substring(0, space)) == linkIdentityOf(label);
}

// Replaces the first well-formed entry of [values] naming [stamp]'s link,
// spelling kept, else adds one at the end.
void _record(List<Object?> values, _Stamp stamp) {
  final label = stamp.link.label;
  final at = values.indexWhere(
    (value) => value is String && _isEntryOf(value, label),
  );
  final written = at < 0 ? label : (values[at]! as String).split(' ').first;
  final entry = '$written ${stamp.fingerprint}';
  if (at < 0) {
    values.add(entry);
  } else {
    values[at] = entry;
  }
}
