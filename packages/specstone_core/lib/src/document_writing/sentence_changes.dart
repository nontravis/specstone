import 'package:specstone_core/src/doc_model/sentences.dart';
import 'package:specstone_core/src/index_query/link_blocks.dart'
    show htmlBlockEndAt;
import 'package:specstone_core/src/journeys/journey_steps.dart'
    show journeyTypeId, stepsSectionId;
import 'package:specstone_core/src/rendering/formatter.dart' show headerKey;
import 'package:specstone_core/src/templates/merged_doc_type.dart';

/// The sentences a draft dropped since its approved copy and the ones it
/// added, each in doc order.
final class SentenceChanges {
  const new({required this.dropped, required this.added});

  final List<String> dropped;
  final List<String> added;
}

/// The lines of a journey's `steps` section that are each one sentence.
const _journeyKeyPrefixes = ['step:', 'after:', 'then:'];

/// Returns the sentences of [lfText], a doc's LF text, as the approval view
/// cuts them.
///
/// An HTML block, a generated block's marker lines included, gives no sentence
/// and ends the open block. A heading that opens with a step number such as
/// `1.` is not cut at that number. When [docType] is the journey type, each
/// `step:`, `after:`, and `then:` line of its `steps` section is one sentence.
List<String> approvalSentencesOf(String lfText, {MergedDocType? docType}) {
  final stepsHeaders = docType?.id == journeyTypeId
      ? {
          for (final section in docType!.sections)
            if (section.id == stepsSectionId) headerKey(section.header),
        }
      : const <String>{};
  return sentencesOf(
    lfText,
    extra: ExtraReading(
      htmlBlockEndAt: htmlBlockEndAt,
      isOwnSentenceLine: stepsHeaders.isEmpty
          ? null
          : (header, line) =>
                stepsHeaders.contains(headerKey(header)) &&
                _journeyKeyPrefixes.any(line.startsWith),
    ),
  );
}

/// Returns the sentences of every text in [lfTexts] cut by
/// [approvalSentencesOf], as one set.
Set<String> sentenceSetOf(
  Iterable<String> lfTexts, {
  MergedDocType? docType,
}) => {
  for (final text in lfTexts) ...approvalSentencesOf(text, docType: docType),
};

/// Returns the sentences [approved] lost and [draft] gained.
///
/// A dropped sentence is one of [approved], the draft's approved copy, that
/// [tree] does not hold; a new one is a sentence of [draft] that [runCopies]
/// does not hold. A sentence is held when the set holds an equal sentence.
/// [draft] and [approved] are LF texts of a doc of type [docType]; [tree] is
/// the sentences of every doc under the docs root and [runCopies] those of the
/// approved copy of each draft the run shows, each built by [sentenceSetOf]. A
/// null [approved] has no sentence to drop. A sentence a doc repeats lists
/// once.
SentenceChanges sentenceChangesOf({
  required String draft,
  required String? approved,
  required Set<String> tree,
  required Set<String> runCopies,
  MergedDocType? docType,
}) => SentenceChanges(
  dropped: approved == null
      ? const []
      : _notIn(tree, approvalSentencesOf(approved, docType: docType)),
  added: _notIn(runCopies, approvalSentencesOf(draft, docType: docType)),
);

List<String> _notIn(Set<String> held, List<String> sentences) => [
  for (final sentence in {...sentences})
    if (!held.contains(sentence)) sentence,
];
