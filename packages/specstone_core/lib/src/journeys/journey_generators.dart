import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/link_scan.dart' show linkScanOf;
import 'package:specstone_core/src/journeys/journey_steps.dart';
import 'package:specstone_core/src/journeys/step_scenarios.dart';
import 'package:specstone_core/src/rendering/generated_blocks.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';

// MARK: - Registry

/// Returns the generators `format` runs for the `journey` doc type.
GeneratorRegistry<DocIndex> journeyGenerators() => GeneratorRegistry<DocIndex>(
  {journeyFlowKind: journeyFlowBlocks, scenarioCopyKind: scenarioCopyBlocks},
  lineRewrites: {scenarioCopyKind: withStepLinks},
);

// MARK: - journey_flow

/// Returns the Mermaid fence that draws [steps], without marker lines.
///
/// Reads the steps only, so a step that names no scenario is drawn too.
String journeyFlowText(JourneySteps steps) {
  final all = steps.steps;
  return [
    '```mermaid',
    'flowchart TD',
    for (final step in all) _nodeLine(step),
    for (var to = 0; to < all.length; to++)
      if (steps.followedIndex(to) case final from?)
        '  s${all[from].number} --> s${all[to].number}',
    for (var from = 0; from < all.length; from++)
      if (steps.thenTargetIndex(from) case final to?
          when steps.followedIndex(to) != from)
        '  s${all[from].number} --> s${all[to].number}',
    '```',
  ].join('\n');
}

/// Returns the flow diagram block for the top of the `flow` section.
List<GeneratedBlock> journeyFlowBlocks(
  Doc doc,
  String _,
  MergedDocType docType,
  DocIndex index,
) => [
  GeneratedBlock(
    kind: journeyFlowKind,
    sectionId: flowSectionId,
    place: const SectionTop(),
    text: journeyFlowText(stepsOfDoc(doc, docType)),
  ),
];

// MARK: - scenario_copy

/// Returns, for each step whose scenario resolves, the scenario's lines below
/// the step's last field line, its links reaching from [docPath]'s folder.
///
/// Each block spans its step, so the step keeps one copy wherever it sat.
List<GeneratedBlock> scenarioCopyBlocks(
  Doc doc,
  String docPath,
  MergedDocType docType,
  DocIndex index,
) => [
  for (final step in stepsOfDoc(doc, docType).steps)
    if (step.target case final target?)
      if (scenarioCopyFor(index, target, journeyPath: docPath) case final copy?)
        GeneratedBlock(
          kind: scenarioCopyKind,
          sectionId: stepsSectionId,
          place: BelowBodyLine(
            step.anchorIndex,
            span: BodySpan(step.headingIndex + 1, step.endIndex),
          ),
          text: copy,
        ),
];

// MARK: - Step links

/// Returns [lfText], the journey at [docPath] parsed as [doc], with each
/// resolving `step:` line written as a link to its scenario.
///
/// An existing link takes the current path and anchor and keeps every other
/// byte. A step that names no scenario stays as written.
String withStepLinks(
  String lfText,
  Doc doc,
  MergedDocType docType,
  DocIndex index, {
  required String docPath,
}) {
  final section = sectionIndexOf(doc, docType, stepsSectionId);
  if (section == null) return lfText;
  final bodyTop =
      bodyStartLine(lfText, doc) + doc.sectionLineIndexes[section] + 1;
  final lines = lfText.split('\n');
  var changed = false;
  for (final step in stepsOfDoc(doc, docType).steps) {
    final at = step.stepIndex;
    final target = step.target;
    if (at == null || target == null) continue;
    final destination = stepDestinationFor(index, target, journeyPath: docPath);
    if (destination == null) continue;
    final written = lines[bodyTop + at];
    final line = step.stepDestination == null
        ? 'step: [${step.stepValue}]($destination)'
        : _withLinkDestination(written, destination);
    if (written == line) continue;
    lines[bodyTop + at] = line;
    changed = true;
  }
  return changed ? lines.join('\n') : lfText;
}

/// Returns [line] with its first inline link's destination, as written
/// between its parentheses or angle brackets, replaced by [destination].
String _withLinkDestination(String line, String destination) {
  final scanned = linkScanOf(
    line,
    firstLine: 0,
  ).destinations.where((d) => d.link != null).firstOrNull;
  if (scanned == null) return line;
  return line.replaceRange(scanned.start, scanned.end, destination);
}

// MARK: - Helpers

String _nodeLine(JourneyStep step) {
  final heading = step.heading.replaceAll('"', '#quot;');
  return '  s${step.number}["${step.number}. $heading"]';
}
