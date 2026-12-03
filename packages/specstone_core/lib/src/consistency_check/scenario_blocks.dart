import 'package:specstone_core/src/consistency_check/models/heading_block.dart';
import 'package:specstone_core/src/doc_model/doc_items.dart'
    show headingItemTextOf, opensHeadingItem;
import 'package:specstone_core/src/doc_model/models/id_read.dart';
import 'package:specstone_core/src/doc_model/reference_grammar.dart';
import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/held_sections.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';

export 'package:specstone_core/src/doc_model/reference_grammar.dart'
    show acceptanceSectionId;

const _statementPrefix = '- **Statement:**';
const _goalIdPrefix = 'PG-';

// MARK: - Held sections

/// Returns the index of the first held section of [content] that maps to
/// [sectionId], or null.
int? heldSectionIndex(
  DocContent content,
  MergedDocType? type,
  String sectionId,
) => heldSectionIndexIn(heldTemplatesOf(content.sections, type), sectionId);

/// Returns the index of the first entry of [templates], as
/// [heldTemplatesOf] returns them, that has the id [sectionId], or null.
int? heldSectionIndexIn(List<MergedSection?> templates, String sectionId) {
  final index = templates.indexWhere((template) => template?.id == sectionId);
  return index < 0 ? null : index;
}

// MARK: - Blocks

/// Returns the ID of [prefix] a `###` [heading] opens with, read from its
/// [headingItemTextOf] text; null for any other heading, a lettered ID, and
/// an unreadable ID.
///
/// A null [prefix] reads the ID the grammar finds by its written prefix.
String? itemHeadingKeyOf(String heading, String? prefix) {
  final text = headingItemTextOf(heading);
  if (text == null) return null;
  final id = prefix == null
      ? readItemIdOfWrittenPrefix(text)
      : readItemId(text, prefix);
  return id is ItemId ? id.written : null;
}

/// Returns the ID a `### PG-` [heading] opens with, as written; null for any
/// other heading, a lettered ID, and an unreadable ID.
String? goalKeyOf(String heading) => itemHeadingKeyOf(heading, _goalIdPrefix);

/// Returns the first unfenced `- **Statement:**` line of [block], trimmed, as
/// an NFR is fingerprinted; empty without one.
String nfrStatementOf(Iterable<BodyLine> block) =>
    block
        .where((line) => !line.fenced)
        .map((line) => line.text.trim())
        .where((text) => text.startsWith(_statementPrefix))
        .firstOrNull ??
    '';

/// Splits [body] into the `###` blocks that [keyOf] names.
///
/// A block runs from its heading line to the next [opensHeadingItem] line
/// outside fenced code, or the end of [body]. [keyOf] names a block from its
/// heading line; null opens no block and closes the one above.
List<HeadingBlock> headingBlocksOf(
  List<BodyLine> body,
  String? Function(String heading) keyOf,
) {
  final blocks = <HeadingBlock>[];
  String? key;
  var lines = <BodyLine>[];
  void close() {
    if (key case final closed?) {
      blocks.add(HeadingBlock(key: closed, lines: lines));
    }
  }

  for (final line in body) {
    if (line.fenced || !opensHeadingItem(line.text)) {
      lines.add(line);
      continue;
    }
    close();
    key = keyOf(line.text);
    lines = [line];
  }
  close();
  return blocks;
}

/// The key of the scenario block [ref] names: `S` and its number's value, so
/// `S06` names `Scenario 6`; null for a lettered or unreadable number.
String? scenarioKeyOf(ScenarioRef ref) => switch (ref.scenario) {
  final number? => 'S$number',
  null => null,
};

/// Returns the `### Scenario <N>` blocks of [body], each keyed `S` and its
/// number's value, as [scenarioKeyOf] names them.
///
/// The first block of a repeated value wins. A heading whose number a
/// letter follows keys no block and ends the one above.
Map<String, String> scenarioBlocksIn(List<BodyLine> body) {
  final blocks = <String, String>{};
  for (final HeadingBlock(:key, :lines) in headingBlocksOf(
    body,
    _scenarioKeyOf,
  )) {
    blocks.putIfAbsent(key, () => _blockText(lines));
  }
  return blocks;
}

/// Returns the `### Scenario <N>` blocks of [story], keyed `S<N>`.
///
/// Reads the `acceptance_criteria` section; empty when [story] holds none.
Map<String, String> storyScenarioBlocks(DocIndex index, IndexedDoc story) =>
    scenarioBlocksOfContent(index.contentOf(story), index.typeOf(story));

/// Returns the `### Scenario <N>` blocks of [content], a doc of [type], keyed
/// `S<N>`; empty when it holds no `acceptance_criteria` section.
Map<String, String> scenarioBlocksOfContent(
  DocContent content,
  MergedDocType? type,
) {
  final section = heldSectionIndex(content, type, acceptanceSectionId);
  if (section == null) return const {};
  return scenarioBlocksIn(
    sectionBodyLines(content.sections, content.lineFacts, section),
  );
}

/// Returns the file line of the heading of each block
/// [scenarioBlocksOfContent] gives, by the same key.
Map<String, int> scenarioHeadingLinesOfContent(
  DocContent content,
  MergedDocType? type,
) {
  final section = heldSectionIndex(content, type, acceptanceSectionId);
  if (section == null) return const {};
  final headings = <String, int>{};
  for (final HeadingBlock(:key, :lines) in headingBlocksOf(
    sectionBodyLines(content.sections, content.lineFacts, section),
    _scenarioKeyOf,
  )) {
    headings.putIfAbsent(key, () => lines.first.line);
  }
  return headings;
}

String? _scenarioKeyOf(String heading) =>
    switch (readScenarioHeading(heading)) {
      ItemId(:final number) => 'S$number',
      _ => null,
    };

String _blockText(List<BodyLine> lines) =>
    lines.map((line) => line.text).join('\n').trimRight();
