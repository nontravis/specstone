import 'package:specstone_core/src/doc_model/doc.dart';
import 'package:specstone_core/src/doc_model/reference_grammar.dart';
import 'package:specstone_core/src/journeys/models/journey_path.dart';
import 'package:specstone_core/src/rendering/generated_blocks.dart';

// MARK: - Constants

/// Id of the journey doc type.
const journeyTypeId = 'journey';

/// Id of the journey section that holds the flow diagram.
const flowSectionId = 'flow';

/// Id of the journey section that holds the steps.
const stepsSectionId = 'steps';

/// Kind of the generated block that draws the journey flow.
const journeyFlowKind = 'journey_flow';

/// Kind of the generated block that pastes a step's scenario.
const scenarioCopyKind = 'scenario_copy';

final _stepHeading = RegExp(r'^### ([0-9]+[a-z]*)\. (.+)$');
const _stepPrefix = 'step:';
const _afterPrefix = 'after:';
const _thenPrefix = 'then:';

// MARK: - StepTarget

/// The story identity and scenario number a step names.
final class StepTarget {
  const new(this.identity, this.scenario);

  final String identity;
  final int scenario;

  /// The journey link label, `<identity>#S<scenario>`.
  String get label => '$identity#S$scenario';

  /// The scenario heading label, `S<scenario>`.
  String get scenarioLabel => 'S$scenario';
}

/// Returns a key line's [value] as a message shows it: `(empty)` when empty.
String shownKeyValue(String value) => value.isEmpty ? '(empty)' : value;

/// Reads [value] as `<story identity> S<N>` through the doc model reference
/// grammar; null when it does not, and for a lettered or oversized number.
StepTarget? readStepTarget(String value) {
  final ref = readStepTargetValue(value);
  final identity = ref?.storyName;
  final scenario = ref?.scenario;
  if (identity == null || scenario == null || !scenario.isValidInt) {
    return null;
  }
  return StepTarget(identity, scenario.toInt());
}

// MARK: - JourneyStep

/// One `### <number>. <heading>` step and the lines a person edits in it.
///
/// Indexes are 0-based lines of the steps section body.
final class JourneyStep {
  const new({
    required this.number,
    required this.heading,
    required this.headingIndex,
    required this.endIndex,
    this.stepWritten,
    this.stepIndex,
    this.afterValue,
    this.afterIndex,
    this.thenValue,
    this.thenIndex,
  });

  final String number;
  final String heading;
  final int headingIndex;

  /// The line past the step: the next readable `### ` line, else the body end.
  final int endIndex;

  /// The trimmed text after the first `step:` line's key, as written.
  final String? stepWritten;
  final int? stepIndex;

  /// The `<story identity> S<N>` value of [stepWritten]: a link's text.
  String? get stepValue {
    final written = stepWritten;
    return written == null ? null : readStepLine(written).value;
  }

  /// The destination of [stepWritten] when it is a link; else null.
  String? get stepDestination {
    final written = stepWritten;
    return written == null ? null : readStepLine(written).destination;
  }

  /// The trimmed value of the first `after:` line of the step.
  final String? afterValue;
  final int? afterIndex;

  /// The trimmed value of the first `then:` line of the step.
  final String? thenValue;
  final int? thenIndex;

  /// Reads [stepValue] as a target; null when absent or unreadable.
  StepTarget? get target {
    final value = stepValue;
    return value == null ? null : readStepTarget(value);
  }

  /// The line a fault about this step points at: its lowest key line, else
  /// the heading.
  int get anchorIndex => [
    ?stepIndex,
    ?afterIndex,
    ?thenIndex,
  ].fold(headingIndex, (lowest, i) => i > lowest ? i : lowest);
}

// MARK: - JourneySteps

/// The steps of one journey and the graph they form.
final class JourneySteps {
  new(this.steps) {
    _followed = [for (var i = 0; i < steps.length; i++) _followedBy(i)];
    final named = [for (var i = 0; i < steps.length; i++) _thenNamedBy(i)];
    final looping = _loopingThens(named);
    _then = [
      for (var i = 0; i < steps.length; i++)
        if (looping.contains(i)) null else named[i],
    ];
    _loopThen = looping.toList()..sort();
    _unresolvedThen = [
      for (var i = 0; i < steps.length; i++)
        if (steps[i].thenValue != null && named[i] == null) i,
    ];
    _followers = _followersOf();
    _onPath = _reachableFromStart();
  }

  /// The steps, in written order.
  final List<JourneyStep> steps;

  late final List<int?> _followed;
  late final List<int?> _then;
  late final List<int> _loopThen;
  late final List<int> _unresolvedThen;
  late final List<List<int>> _followers;
  late final List<bool> _onPath;

  /// The index of the step that step [i] follows; null for the first step and
  /// for a step whose `after:` names no step written above it.
  int? followedIndex(int i) => _followed[i];

  /// The index of the step that step [i] goes on to by its kept `then:`; null
  /// when it has none, it is unresolved, or it closes a loop.
  int? thenTargetIndex(int i) => _then[i];

  /// Headings whose number a heading above carries.
  List<int> get duplicateIndexes => [
    for (var i = 0; i < steps.length; i++)
      if (steps.take(i).any((s) => s.number == steps[i].number)) i,
  ];

  /// Steps whose `after:` names no step written above them.
  List<int> get unresolvedAfterIndexes => [
    for (var i = 0; i < steps.length; i++)
      if (steps[i].afterValue != null && _followed[i] == null) i,
  ];

  /// Steps whose `then:` names no step, or the step itself.
  List<int> get unresolvedThenIndexes => List.unmodifiable(_unresolvedThen);

  /// Steps whose `then:` closes a loop, so it is dropped.
  List<int> get loopThenIndexes => List.unmodifiable(_loopThen);

  /// Steps that lie on no path.
  List<int> get offPathIndexes => [
    for (var i = 0; i < steps.length; i++)
      if (!_onPath[i]) i,
  ];

  /// Every route from the start to a step with no follower.
  ///
  /// Ordered by the written position of the last step; paths ending at one
  /// step print the one with no `via` first, then by the written order of the
  /// `via` steps.
  late final List<JourneyPath> paths = _walkPaths();

  int? _followedBy(int i) {
    if (i == 0) return null;
    final after = steps[i].afterValue;
    return after == null ? i - 1 : _firstNumbered(after, below: i);
  }

  int? _thenNamedBy(int i) {
    final then = steps[i].thenValue;
    if (then == null) return null;
    final target = _firstNumbered(then, below: steps.length);
    return target == i ? null : target;
  }

  /// The first step below index [below] that carries [number].
  int? _firstNumbered(String number, {required int below}) {
    final named = steps
        .take(below)
        .toList()
        .indexWhere((s) => s.number == number);
    return named < 0 ? null : named;
  }

  /// The steps whose `then:` target reaches back to them over every follow
  /// edge and every named `then:` edge, all tested at once.
  Set<int> _loopingThens(List<int?> named) {
    final graph = List.generate(steps.length, (_) => <int>[]);
    for (var i = 0; i < steps.length; i++) {
      if (_followed[i] case final followed?) graph[followed].add(i);
      if (named[i] case final target?) graph[i].add(target);
    }
    return {
      for (var i = 0; i < steps.length; i++)
        if (named[i] case final target? when _reaches(graph, target, i)) i,
    };
  }

  bool _reaches(List<List<int>> graph, int from, int to) {
    final seen = {from};
    final pending = [from];
    while (pending.isNotEmpty) {
      final at = pending.removeLast();
      if (at == to) return true;
      for (final next in graph[at]) {
        if (seen.add(next)) pending.add(next);
      }
    }
    return false;
  }

  /// Per step, the steps that follow it, then its kept `then:` target when no
  /// follow edge names it already.
  List<List<int>> _followersOf() {
    final followers = List.generate(steps.length, (_) => <int>[]);
    for (var i = 0; i < steps.length; i++) {
      if (_followed[i] case final followed?) followers[followed].add(i);
    }
    for (var i = 0; i < steps.length; i++) {
      if (_then[i] case final target? when !followers[i].contains(target)) {
        followers[i].add(target);
      }
    }
    return followers;
  }

  List<bool> _reachableFromStart() {
    final reached = List.filled(steps.length, false);
    if (steps.isEmpty) return reached;
    reached[0] = true;
    final pending = [0];
    while (pending.isNotEmpty) {
      for (final next in _followers[pending.removeLast()]) {
        if (!reached[next]) {
          reached[next] = true;
          pending.add(next);
        }
      }
    }
    return reached;
  }

  List<JourneyPath> _walkPaths() {
    if (steps.isEmpty) return const [];
    final found = <JourneyPath>[];
    void walk(List<int> chain, List<int> via) {
      final at = chain.last;
      final followers = _followers[at];
      if (followers.isEmpty) {
        found.add(JourneyPath(steps: List.of(chain), via: List.of(via)));
        return;
      }
      for (final next in followers) {
        final byThen = _then[at] == next && _followed[next] != at;
        walk([...chain, next], [...via, if (byThen) at]);
      }
    }

    walk([0], const []);
    return found..sort(_comparePaths);
  }
}

/// Orders by the last step, then the path with no `via`, then `via` by index.
int _comparePaths(JourneyPath a, JourneyPath b) {
  final byLast = a.steps.last.compareTo(b.steps.last);
  if (byLast != 0) return byLast;
  for (var i = 0; i < a.via.length && i < b.via.length; i++) {
    final byVia = a.via[i].compareTo(b.via[i]);
    if (byVia != 0) return byVia;
  }
  return a.via.length.compareTo(b.via.length);
}

// MARK: - Reading

/// Reads the steps of [stepsBody], the body of the `steps` section.
///
/// Fenced lines and lines of generated blocks of [blockKinds] are skipped.
JourneySteps readJourneySteps(
  String stepsBody, {
  required Set<String> blockKinds,
}) {
  final lines = stepsBody.split('\n');
  final fenced = fencedLines(lines);
  final generated = generatedBlockLines(lines, blockKinds);
  final readable = [
    for (var i = 0; i < lines.length; i++) !fenced[i] && !generated[i],
  ];

  final steps = <JourneyStep>[];
  for (var i = 0; i < lines.length; i++) {
    if (!readable[i]) continue;
    final heading = _stepHeading.firstMatch(lines[i]);
    if (heading == null) continue;
    final end = _regionEnd(lines, readable, i);
    steps.add(_readStep(lines, readable, i, end, heading));
  }
  return JourneySteps(steps);
}

/// Returns the index of the next readable `### ` line after [from], or the
/// body end.
int _regionEnd(List<String> lines, List<bool> readable, int from) {
  for (var i = from + 1; i < lines.length; i++) {
    if (readable[i] && lines[i].startsWith('### ')) return i;
  }
  return lines.length;
}

JourneyStep _readStep(
  List<String> lines,
  List<bool> readable,
  int headingIndex,
  int end,
  RegExpMatch heading,
) {
  final start = headingIndex + 1;
  final stepIndex = _firstLine(lines, readable, _stepPrefix, start, end);
  final afterIndex = _firstLine(lines, readable, _afterPrefix, start, end);
  final thenIndex = _firstLine(lines, readable, _thenPrefix, start, end);
  return JourneyStep(
    number: heading.group(1)!,
    heading: heading.group(2)!.trim(),
    headingIndex: headingIndex,
    endIndex: end,
    stepWritten: stepIndex == null
        ? null
        : _valueOf(lines[stepIndex], _stepPrefix),
    stepIndex: stepIndex,
    afterValue: afterIndex == null
        ? null
        : _valueOf(lines[afterIndex], _afterPrefix),
    afterIndex: afterIndex,
    thenValue: thenIndex == null
        ? null
        : _valueOf(lines[thenIndex], _thenPrefix),
    thenIndex: thenIndex,
  );
}

int? _firstLine(
  List<String> lines,
  List<bool> readable,
  String prefix,
  int start,
  int end,
) {
  for (var i = start; i < end; i++) {
    if (readable[i] && lines[i].startsWith(prefix)) return i;
  }
  return null;
}

String _valueOf(String line, String prefix) =>
    line.substring(prefix.length).trim();
