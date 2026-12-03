import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/doc_model/reference_grammar.dart';
import 'package:specstone_core/src/journeys/journey_steps.dart';
import 'package:specstone_core/src/rendering/formatter.dart' show headerKey;

const _stepPrefix = 'step:';

/// Returns [lf] with each `step:` value of the section headed [header] that
/// reads `<story identity> S<N>` set to `<story identity>#S<N>`.
///
/// A link keeps its destination and every byte but the one space of its text.
/// Lines in a fence or a generated block of [blockKinds] stay as written, as
/// does [lf] without such a section.
String withJourneyStepRefs(
  String lf, {
  required String header,
  required Set<String> blockKinds,
}) {
  final doc = Doc.parse(lf);
  final key = headerKey(header);
  final index = doc.sections.indexWhere((s) => headerKey(s.headerText) == key);
  if (index < 0) return lf;
  final lines = doc.afterFrontmatter.split('\n');
  final start = doc.sectionLineIndexes[index] + 1;
  final steps = readJourneySteps(
    doc.sections[index].body,
    blockKinds: blockKinds,
  );
  for (final step in steps.steps) {
    final written = step.stepWritten;
    final stepIndex = step.stepIndex;
    if (written == null || stepIndex == null) continue;
    final fixed = _withHashedValue(written);
    if (fixed == null) continue;
    final line = lines[start + stepIndex];
    final at = line.indexOf(written, _stepPrefix.length);
    lines[start + stepIndex] = line.replaceRange(
      at,
      at + written.length,
      fixed,
    );
  }
  final frontmatterLength = lf.length - doc.afterFrontmatter.length;
  return lf.substring(0, frontmatterLength) + lines.join('\n');
}

/// Returns the step value [written] with the space before its closing `S<N>`
/// swapped for `#`, in a link's text for a link; null when it reads no spaced
/// form or its raw text holds no space.
String? _withHashedValue(String written) {
  final line = readStepLine(written);
  if (readSpacedStepTarget(line.value) == null) return null;
  final text = line.text;
  if (text == null) return _hashed(written);
  final hashed = _hashed(text);
  return hashed == null
      ? null
      : '[$hashed${written.substring(1 + text.length)}';
}

String? _hashed(String text) {
  final space = text.lastIndexOf(' ');
  return space < 0 ? null : text.replaceRange(space, space + 1, '#');
}
