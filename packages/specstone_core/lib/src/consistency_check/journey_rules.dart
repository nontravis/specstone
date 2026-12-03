import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/doc_model/reference_grammar.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/journeys/journey_steps.dart';
import 'package:specstone_core/src/journeys/step_scenarios.dart';

/// Returns the `journey_step_unresolved`, `journey_after_unresolved`,
/// `journey_step_duplicate`, `journey_then_unresolved`, and
/// `journey_then_loop` findings of [doc].
///
/// Yields nothing unless [doc] is a journey whose type holds the `steps`
/// section. Each finding sits on the line of the key it reports, else
/// on the step heading.
Iterable<Finding> checkJourneySteps(
  CheckContext context,
  IndexedDoc doc,
) sync* {
  if (doc.docTypeId != journeyTypeId ||
      !context.typeHoldsSection(journeyTypeId, stepsSectionId)) {
    return;
  }
  final section = context.heldIndexOf(doc, stepsSectionId);
  if (section == null) return;
  final body = context.bodyLinesOf(doc, section);
  int lineOf(int bodyIndex) => body[bodyIndex].line;

  final steps = stepsOfIndexed(context.index, doc);
  for (final step in steps.steps) {
    if (_resolves(context, step)) continue;
    final value = step.stepWritten;
    yield context.finding(
      doc,
      FindingKind.journeyStepUnresolved,
      line: lineOf(step.stepIndex ?? step.headingIndex),
      message: value == null
          ? 'the step has no step: line'
          : _unresolvedMessage(step, value),
      keys: {'step': value ?? ''},
    );
  }
  for (final i in steps.unresolvedAfterIndexes) {
    final step = steps.steps[i];
    yield context.finding(
      doc,
      FindingKind.journeyAfterUnresolved,
      line: lineOf(step.afterIndex!),
      message:
          'after: ${shownKeyValue(step.afterValue!)} names no step written '
          'above it',
      keys: {'after': step.afterValue!},
    );
  }
  for (final i in steps.duplicateIndexes) {
    final step = steps.steps[i];
    yield context.finding(
      doc,
      FindingKind.journeyStepDuplicate,
      line: lineOf(step.headingIndex),
      message: 'step number ${step.number} is carried by a step above',
      keys: {'number': step.number},
    );
  }
  for (final i in steps.unresolvedThenIndexes) {
    final step = steps.steps[i];
    yield context.finding(
      doc,
      FindingKind.journeyThenUnresolved,
      line: lineOf(step.thenIndex!),
      message:
          'step ${step.number} goes on to no step '
          '${shownKeyValue(step.thenValue!)}',
      keys: {'then': step.thenValue!},
    );
  }
  for (final i in steps.loopThenIndexes) {
    final step = steps.steps[i];
    yield context.finding(
      doc,
      FindingKind.journeyThenLoop,
      line: lineOf(step.thenIndex!),
      message:
          'step ${step.number} goes on to step ${step.thenValue}, '
          'which closes a loop',
      keys: {'then': step.thenValue!},
    );
  }
}

bool _resolves(CheckContext context, JourneyStep step) {
  final target = step.target;
  if (target == null) return false;
  final story = storyNamed(context.index, target.identity);
  return story != null &&
      context.scenarioBlocksOf(story).containsKey(target.scenarioLabel);
}

/// Returns the message of an unresolved [step] whose `step:` line is [written]:
/// the new form to write when the value is the old spaced one.
String _unresolvedMessage(JourneyStep step, String written) {
  final spaced = readSpacedStepTarget(step.stepValue ?? '');
  if (spaced != null) {
    return 'step: ${step.stepValue} is the old form; write ${spaced.label}';
  }
  return 'step: ${shownKeyValue(written)} names no scenario a story holds';
}
