import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/consistency_check/mermaid_node_run.dart';
import 'package:specstone_core/src/consistency_check/mermaid_parser.dart';
import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/index_query/diagram_parse.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/mermaid_blocks.dart';
import 'package:specstone_core/src/index_query/models/mermaid_block.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/rendering/line_ending.dart';
import 'package:specstone_core/src/templates/check_settings.dart';

/// The start of the warning a run adds when Node did not answer every block.
const mermaidParseSkipPrefix = 'Mermaid parse skipped: ';
const _notStoredPrefix = 'Mermaid parse results not stored: ';

final _whitespaceRun = RegExp(r'\s+');

/// The `diagram_parse_failed` and `diagram_parse_timed_out` findings of one
/// run and the warnings its parse adds.
final class MermaidParseReport {
  const new({required this.findings, required this.warnings});

  final List<Finding> findings;

  /// The skip warning, then the not-stored warning, each at most once.
  final List<String> warnings;
}

/// Returns a `diagram_parse_failed` finding for each Mermaid block of [docs]
/// the bundled parser refuses, and a `diagram_parse_timed_out` finding for each
/// block a run past its budget left unanswered.
///
/// Stored results answer first; the blocks with none go, one per text, to a
/// single [runner] call, Node by default, whose answers are stored through
/// [session]. An Index that refuses the write keeps the findings and adds the
/// not-stored warning.
Future<MermaidParseReport> checkMermaidParses(
  ReadSession session,
  CheckContext context,
  List<IndexedDoc> docs, {
  MermaidNodeRun? runner,
}) async =>
    (await startMermaidParses(session, context, docs, runner: runner)).finish();

/// Starts the parse of the Mermaid blocks of [docs] that have no stored
/// result, so the caller can work while it runs.
///
/// Returns once the child runs. [MermaidParseStart.finish] reads the stored
/// results the same way [checkMermaidParses] does.
Future<MermaidParseStart> startMermaidParses(
  ReadSession session,
  CheckContext context,
  List<IndexedDoc> docs, {
  MermaidNodeRun? runner,
}) async {
  final hashes = {
    for (final doc in docs) ..._blocksOf(context, doc).map((b) => b.hash),
  };
  final stored = session.store.diagramParsesOf(
    hashes,
    parserHash: mermaidParserHash,
  );
  final pending = _pendingBlocks(
    context,
    docs,
    hashes.difference(stored.keys.toSet()),
  );
  final running = pending.isEmpty
      ? null
      : await (runner ??
                MermaidNodeRun(
                  timeout: session.project.check.mermaidParseTimeout,
                ))
            .begin(pending);
  return MermaidParseStart._(session, context, docs, stored, running, {
    for (final block in pending) block.hash,
  });
}

/// A Mermaid parse in flight: the stored results and the child that parses
/// the rest.
final class MermaidParseStart {
  const new _(
    this._session,
    this._context,
    this._docs,
    this._stored,
    this._running,
    this._pendingHashes,
  );

  final ReadSession _session;
  final CheckContext _context;
  final List<IndexedDoc> _docs;
  final Map<String, DiagramParse> _stored;
  final RunningParse? _running;

  /// The hashes of the blocks the child was handed.
  final Set<String> _pendingHashes;

  /// Completes when the child holds every byte it needs, at once when no
  /// block waits for it.
  Future<void> get fed => _running?.fed ?? Future.value();

  /// Stops the child and drops its answers; for a run that ends before
  /// [finish].
  Future<void> cancel() async => _running?.cancel();

  /// Waits for the child, stores its answers, and returns the report.
  Future<MermaidParseReport> finish() async {
    final running = _running;
    final outcome = running == null ? null : await running.finish();
    final fresh = outcome == null
        ? const _FreshParse(rows: {}, warnings: [])
        : _storedFresh(_session, outcome);
    final results = {..._stored, ...fresh.rows};
    final timedOut = switch (outcome) {
      NodeParseOutcome(:final answered, timedOutAfter: final after?) =>
        _TimedOut(
          after: after,
          hashes: _pendingHashes.difference(answered.keys.toSet()),
        ),
      _ => null,
    };
    return MermaidParseReport(
      findings: [
        for (final doc in _docs)
          ..._findingsOf(_context, doc, results, timedOut),
      ],
      warnings: fresh.warnings,
    );
  }
}

/// Returns [raw] on one line: each whitespace run, line breaks included, made
/// one space, and the ends trimmed.
String oneLineMessage(String raw) => raw.trim().replaceAll(_whitespaceRun, ' ');

/// The rows one runner call answered, and the warnings it gave.
final class _FreshParse {
  const new({required this.rows, required this.warnings});

  final Map<String, DiagramParse> rows;
  final List<String> warnings;
}

/// The blocks a run past its [after] budget left unanswered, by hash.
final class _TimedOut {
  const new({required this.after, required this.hashes});

  final Duration after;
  final Set<String> hashes;

  String get message =>
      'Mermaid parse timed out after ${after.inSeconds} s; raise '
      '$checkKey.$mermaidParseTimeoutKey in the project config';
}

List<MermaidBlock> _blocksOf(CheckContext context, IndexedDoc doc) =>
    context.contentOf(doc).lineFacts.mermaidBlocks;

/// Returns one block per text of [missing], read from the docs that hold it.
List<PendingBlock> _pendingBlocks(
  CheckContext context,
  List<IndexedDoc> docs,
  Set<String> missing,
) {
  if (missing.isEmpty) return const [];
  final pending = <String, PendingBlock>{};
  for (final doc in docs) {
    if (!_blocksOf(context, doc).any((b) => missing.contains(b.hash))) {
      continue;
    }
    final text = toLf(context.contentOf(doc).text);
    for (final source in mermaidSourcesOf(Doc.parse(text), text)) {
      final hash = source.hash;
      if (!missing.contains(hash)) continue;
      pending.putIfAbsent(
        hash,
        () => PendingBlock(hash: hash, text: source.text),
      );
    }
  }
  return [...pending.values];
}

/// Stores the rows [outcome] answered and returns them with the warnings.
_FreshParse _storedFresh(ReadSession session, NodeParseOutcome outcome) {
  final rows = [for (final row in outcome.answered.values) _oneLined(row)];
  final notStored = rows.isEmpty ? null : _storeOf(session, rows);
  return _FreshParse(
    rows: {for (final row in rows) row.blockHash: row},
    warnings: [
      if (outcome.skipReason case final reason?)
        '$mermaidParseSkipPrefix$reason',
      ?notStored,
    ],
  );
}

/// Deletes the stored parse rows of blocks no indexed doc holds.
///
/// Only a run over the whole project may call it: a run on one doc sees that
/// doc's blocks alone. It writes as the code file cache does: only when a row
/// goes, with no doc generation moved, and a busy Index keeps the rows.
void pruneMermaidParses(ReadSession session, CheckContext context) {
  final held = {
    for (final doc in context.index.docs)
      ..._blocksOf(context, doc).map((b) => b.hash),
  };
  final gone = [...session.store.diagramParseHashes().difference(held)];
  if (gone.isEmpty) return;
  try {
    session.writeIndex(
      (store) => store.deleteDiagramParses(gone),
      codeFactsOnly: true,
    );
  } on IndexFault {
    return;
  }
}

/// Stores [rows] in one transaction; returns the not-stored warning when the
/// Index refuses the write.
String? _storeOf(ReadSession session, List<DiagramParse> rows) {
  try {
    session.writeIndex(
      (store) => store.putDiagramParses(rows, parserHash: mermaidParserHash),
    );
    return null;
  } on IndexFault catch (fault) {
    return '$_notStoredPrefix${fault.code.wire}';
  }
}

DiagramParse _oneLined(DiagramParse row) {
  final message = row.message;
  return DiagramParse(
    blockHash: row.blockHash,
    diagram: row.diagram,
    parses: row.parses,
    message: message == null ? null : oneLineMessage(message),
    blockLine: row.blockLine,
  );
}

Iterable<Finding> _findingsOf(
  CheckContext context,
  IndexedDoc doc,
  Map<String, DiagramParse> results,
  _TimedOut? timedOut,
) sync* {
  for (final block in _blocksOf(context, doc)) {
    final row = results[block.hash];
    if (row == null &&
        timedOut != null &&
        timedOut.hashes.contains(block.hash)) {
      yield context.finding(
        doc,
        FindingKind.diagramParseTimedOut,
        line: block.fenceLine,
        message: timedOut.message,
        keys: {'seconds': timedOut.after.inSeconds},
      );
      continue;
    }
    if (row == null || row.parses) continue;
    yield context.finding(
      doc,
      FindingKind.diagramParseFailed,
      line: block.fenceLine + (row.blockLine ?? 0),
      message: row.message ?? '',
      keys: {'diagram': ?row.diagram},
    );
  }
}
