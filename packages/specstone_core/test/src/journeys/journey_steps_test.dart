import 'package:specstone_core/src/journeys/journey_steps.dart';
import 'package:specstone_core/src/journeys/models/journey_path.dart';
import 'package:test/test.dart';

JourneySteps _read(List<String> lines, {Set<String> blockKinds = const {}}) =>
    readJourneySteps(lines.join('\n'), blockKinds: blockKinds);

List<String> _numbers(JourneySteps steps) => [
  for (final step in steps.steps) step.number,
];

List<String> _pathNumbers(JourneySteps steps, JourneyPath path) => [
  for (final i in path.steps) steps.steps[i].number,
];

List<List<int>> _stepIndexes(JourneySteps steps) => [
  for (final path in steps.paths) path.steps,
];

List<List<int>> _viaIndexes(JourneySteps steps) => [
  for (final path in steps.paths) path.via,
];

const _main = ['### 1. A', '### 2. B', '### 3. C', '### 4. D', '### 5. E'];

void main() {
  group('constants', () {
    test('the journey ids and generated kinds', () {
      expect(journeyTypeId, 'journey');
      expect(flowSectionId, 'flow');
      expect(stepsSectionId, 'steps');
      expect(journeyFlowKind, 'journey_flow');
      expect(scenarioCopyKind, 'scenario_copy');
    });
  });

  group('paths', () {
    test('steps 1 to 5 and 3x after 2 give the paths '
        '5 and 3x', () {
      final steps = _read([
        '### 1. Start',
        '### 2. Next',
        '### 3. Third',
        '### 4. Fourth',
        '### 5. Fifth',
        '### 3x. Branch',
        'step: a/b#S1',
        'after: 2',
      ]);

      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 1, 5],
      ]);
      expect(_viaIndexes(steps), [<int>[], <int>[]]);
      expect(steps.offPathIndexes, isEmpty);
    });

    test('3x written before 4 makes 4 follow 3x', () {
      final steps = _read([
        '### 1. One',
        '### 2. Two',
        '### 3. Three',
        '### 3x. Branch',
        'step: a/b#S1',
        'after: 2',
        '### 4. Four',
        '### 5. Five',
      ]);

      expect(steps.followedIndex(4), 3);
      expect(steps.paths.map((p) => _pathNumbers(steps, p).last), ['3', '5']);
    });

    test('an after: naming the step directly above is the '
        'same as none', () {
      final withAfter = _read([
        '### 1. A',
        '### 2. B',
        'step: a/b#S1',
        'after: 1',
      ]);
      final without = _read(['### 1. A', '### 2. B']);

      expect(withAfter.followedIndex(1), 0);
      expect(withAfter.paths, without.paths);
      expect(withAfter.unresolvedAfterIndexes, isEmpty);
    });

    test('an after: naming no step, or a step below, is '
        'unresolved and its step is on no path', () {
      final none = _read(['### 1. A', '### 2. B', 'step: a/b#S1', 'after: 7']);
      expect(none.unresolvedAfterIndexes, [1]);
      expect(none.offPathIndexes, [1]);
      expect(_stepIndexes(none), [
        [0],
      ]);
      expect(none.followedIndex(1), isNull);

      final below = _read([
        '### 1. A',
        '### 3x. Branch',
        'step: a/b#S1',
        'after: 4',
        '### 4. D',
      ]);
      expect(below.unresolvedAfterIndexes, [1]);
      expect(below.offPathIndexes, [1, 2]);
      expect(_stepIndexes(below), [
        [0],
      ]);
    });

    test('a second ### 3. heading is a duplicate, and an '
        'after: 3 below it follows the first step 3', () {
      final steps = _read([
        '### 1. A',
        '### 3. First three',
        '### 3. Second three',
        '### 4. Four',
        'step: a/b#S1',
        'after: 3',
      ]);

      expect(steps.duplicateIndexes, [2]);
      expect(steps.followedIndex(3), 1);
      expect(steps.unresolvedAfterIndexes, isEmpty);
    });

    test('an after: on the first step names no step above '
        'it', () {
      final steps = _read(['### 1. A', 'step: a/b#S1', 'after: 1', '### 2. B']);

      expect(steps.unresolvedAfterIndexes, [0]);
      expect(_stepIndexes(steps), [
        [0, 1],
      ]);
    });

    test('one step gives one path and no step gives none', () {
      final one = _read(['### 1. Only']);
      expect(_stepIndexes(one), [
        [0],
      ]);
      expect(one.followedIndex(0), isNull);

      final none = _read(['just text', '']);
      expect(none.steps, isEmpty);
      expect(none.paths, isEmpty);
      expect(none.offPathIndexes, isEmpty);
    });

    test('text above the first heading is no step', () {
      final steps = _read(['step: a/b#S1', 'after: 1', '### 1. A']);

      expect(_numbers(steps), ['1']);
      expect(steps.steps.single.stepValue, isNull);
      expect(steps.steps.single.headingIndex, 2);
    });
  });

  group('then: edges', () {
    test('an after: above the step: line names the branch', () {
      final steps = _read([
        '### 1. A',
        '### 2. B',
        '### 3. C',
        '### 2x. Branch',
        'after: 1',
        'step: a/b#S1',
      ]);

      expect(steps.followedIndex(3), 0);
      expect(steps.unresolvedAfterIndexes, isEmpty);
      expect(_stepIndexes(steps), [
        [0, 1, 2],
        [0, 3],
      ]);
    });

    test('then: 3 on 2x gives the path 5-via-2x', () {
      final steps = _read([..._main, '### 2x. Branch', 'after: 1', 'then: 3']);

      expect(steps.steps[5].thenValue, '3');
      expect(steps.steps[5].thenIndex, 7);
      expect(steps.thenTargetIndex(5), 2);
      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 5, 2, 3, 4],
      ]);
      expect(_viaIndexes(steps), [
        <int>[],
        [5],
      ]);
    });

    test('a then: naming no step is dropped', () {
      final steps = _read([..._main, '### 2x. Branch', 'after: 1', 'then: 9']);

      expect(steps.unresolvedThenIndexes, [5]);
      expect(steps.loopThenIndexes, isEmpty);
      expect(steps.thenTargetIndex(5), isNull);
      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 5],
      ]);
    });

    test('a then: naming its own step is dropped', () {
      final steps = _read(['### 1. A', '### 2x. Branch', 'then: 2x']);

      expect(steps.unresolvedThenIndexes, [1]);
      expect(steps.loopThenIndexes, isEmpty);
      expect(steps.thenTargetIndex(1), isNull);
    });

    test('a then: to an off-path step puts it on a path', () {
      final steps = _read([
        '### 1. A',
        '### 2. B',
        '### 3. C',
        '### 4x. Off',
        'after: 9',
        '### 2x. Branch',
        'after: 1',
        'then: 4x',
      ]);

      expect(steps.offPathIndexes, isEmpty);
      expect(_stepIndexes(steps), [
        [0, 1, 2],
        [0, 4, 3],
      ]);
      expect(_viaIndexes(steps), [
        <int>[],
        [4],
      ]);
    });

    test('a then: of an off-path step leaves both ends as they are', () {
      final steps = _read([
        '### 1. A',
        '### 2. B',
        '### 3x. Off',
        'after: 9',
        'then: 2',
      ]);

      expect(steps.offPathIndexes, [2]);
      expect(_stepIndexes(steps), [
        [0, 1],
      ]);
    });

    test('two then: lines closing a loop are both dropped', () {
      final steps = _read([
        '### 1. A',
        '### 2x. X',
        'after: 1',
        'then: 3y',
        '### 2y. Y',
        'after: 1',
        '### 3y. Z',
        'after: 2y',
        'then: 2x',
      ]);

      expect(steps.loopThenIndexes, [1, 3]);
      expect(steps.unresolvedThenIndexes, isEmpty);
      expect(steps.thenTargetIndex(1), isNull);
      expect(steps.thenTargetIndex(3), isNull);
      expect(_stepIndexes(steps), [
        [0, 1],
        [0, 2, 3],
      ]);
    });

    test('a then: naming an earlier step is dropped', () {
      final steps = _read([
        '### 1. A',
        '### 2x. Branch',
        'after: 1',
        'then: 1',
      ]);

      expect(steps.loopThenIndexes, [1]);
      expect(steps.thenTargetIndex(1), isNull);
      expect(_stepIndexes(steps), [
        [0, 1],
      ]);
    });

    test('paths with longer via lists order by each via step', () {
      final steps = _read([
        ..._main,
        '### 2x. A branch',
        'after: 1',
        'then: 3',
        '### 3x. B branch',
        'after: 3',
        'then: 5',
        '### 3y. C branch',
        'after: 3',
        'then: 5',
      ]);

      expect(_viaIndexes(steps), [
        <int>[],
        [5],
        [5, 6],
        [5, 7],
        [6],
        [7],
      ]);
    });

    test('paths ending at one step print bare, then by via', () {
      final steps = _read([
        ..._main,
        '### 4x. Late branch',
        'after: 2',
        'then: 5',
        '### 2x. Early branch',
        'after: 1',
        'then: 5',
      ]);

      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 1, 5, 4],
        [0, 6, 4],
      ]);
      expect(_viaIndexes(steps), [
        <int>[],
        [5],
        [6],
      ]);
    });

    test('a journey with no then: keeps its paths', () {
      final steps = _read([..._main, '### 3x. Branch', 'after: 2']);

      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 1, 5],
      ]);
      expect(_viaIndexes(steps), [<int>[], <int>[]]);
      expect(steps.unresolvedThenIndexes, isEmpty);
      expect(steps.loopThenIndexes, isEmpty);
    });

    test('a then: step another step follows gives both routes', () {
      final steps = _read([
        ..._main,
        '### 2x. Branch',
        'after: 1',
        'then: 3',
        '### 2y. Below',
      ]);

      expect(_stepIndexes(steps), [
        [0, 1, 2, 3, 4],
        [0, 5, 2, 3, 4],
        [0, 5, 6],
      ]);
      expect(_viaIndexes(steps), [
        <int>[],
        [5],
        <int>[],
      ]);
    });

    test('a then: naming a repeated number names the first', () {
      final steps = _read([
        '### 1. A',
        '### 3. First',
        '### 3. Second',
        '### 2x. Branch',
        'after: 1',
        'then: 3',
      ]);

      expect(steps.thenTargetIndex(3), 1);
      expect(steps.unresolvedThenIndexes, isEmpty);
    });

    test('a then: naming the step already below it adds no second route', () {
      final steps = _read(['### 1. A', '### 2. B', 'then: 3', '### 3. C']);

      expect(_stepIndexes(steps), [
        [0, 1, 2],
      ]);
      expect(_viaIndexes(steps), [<int>[]]);
    });

    test('a JourneyPath compares by its two lists', () {
      expect(
        const JourneyPath(steps: [0, 1], via: [1]),
        const JourneyPath(steps: [0, 1], via: [1]),
      );
      expect(
        const JourneyPath(steps: [0, 1], via: [1]),
        isNot(const JourneyPath(steps: [0, 1], via: [])),
      );
    });
  });

  group('step lines', () {
    test('step: setup_migration/set_up_new_project#S1 reads '
        'as that story and Scenario 1', () {
      final step = _read([
        '### 1. Set up',
        'step: setup_migration/set_up_new_project#S1',
      ]).steps.single;

      expect(step.target!.identity, 'setup_migration/set_up_new_project');
      expect(step.target!.scenario, 1);
      expect(step.target!.label, 'setup_migration/set_up_new_project#S1');
      expect(step.target!.scenarioLabel, 'S1');
      expect(step.number, '1');
      expect(step.heading, 'Set up');
      expect(step.headingIndex, 0);
      expect(step.stepIndex, 1);
    });

    test('a value that does not read as <story identity>#S<N> gives no '
        'target', () {
      expect(readStepTarget('login'), isNull);
      expect(readStepTarget('login/email_login'), isNull);
      expect(readStepTarget('login#S'), isNull);
      expect(readStepTarget('login/email  S1'), isNull);
      expect(readStepTarget('login/email S2'), isNull);
      expect(readStepTarget('login#S99999999999999999999'), isNull);
      expect(readStepTarget('setup_migration/set_up_new_project#S1a'), isNull);
      expect(readStepTarget('login/email#S2')!.label, 'login/email#S2');
    });

    test('a step number keeps its letters', () {
      final steps = _read(['### 3x. Branch', 'step: a/b#S1']).steps;

      expect(steps.single.number, '3x');
      expect(steps.single.target!.label, 'a/b#S1');
    });

    test('free text in a step is kept and read by nothing', () {
      final steps = _read([
        '### 1. A',
        'Some prose about the step.',
        '- a bullet',
        'step: a/b#S1',
        'more prose with step: inside',
        'after: 1',
        '### 2. B',
        'step: a/b#S2',
        'after: 1',
      ]);

      expect(steps.steps[0].stepIndex, 3);
      expect(steps.steps[0].afterIndex, 5);
      expect(steps.steps[1].afterIndex, 8);
      expect(_stepIndexes(steps), [
        [0, 1],
      ]);
    });

    test('a heading with no step: line has no stepValue and no '
        'target', () {
      final step = _read(['### 1. A', 'after: 1']).steps.single;

      expect(step.stepValue, isNull);
      expect(step.stepIndex, isNull);
      expect(step.target, isNull);
      expect(step.afterValue, '1');
      expect(step.anchorIndex, 1);
    });

    test('anchorIndex is the lowest key line, else heading', () {
      final steps = _read(['### 1. A', 'step: a/b#S1', 'after: 1']).steps;
      expect(steps.single.anchorIndex, 1 + 1);

      final afterAbove = _read(['### 1. A', 'after: 1', 'step: a/b#S1']);
      expect(afterAbove.steps.single.anchorIndex, 1 + 1);

      final stepOnly = _read(['### 1. A', 'step: a/b#S1']).steps.single;
      expect(stepOnly.anchorIndex, 1);

      final thenLast = _read(['### 1. A', 'step: a/b#S1', 'then: 2']);
      expect(thenLast.steps.single.anchorIndex, 1 + 1);

      final bare = _read(['### 1. A']).steps.single;
      expect(bare.anchorIndex, 0);
    });

    test('a spaced value does not read, a trailing space does', () {
      final spaced = _read(['### 1. A', 'step: a/b S1']).steps.single;
      expect(spaced.target, isNull);
      expect(spaced.stepValue, 'a/b S1');

      final trailing = _read(['### 1. A', 'step: a/b#S1 ']).steps.single;
      expect(trailing.stepValue, 'a/b#S1');
      expect(trailing.target!.label, 'a/b#S1');
    });

    test('a step: link names the scenario its text names', () {
      final step = _read([
        '### 1. A',
        'step: [a/b#S2](../other/c.md#scenario-9)',
      ]).steps.single;

      expect(step.stepWritten, '[a/b#S2](../other/c.md#scenario-9)');
      expect(step.stepValue, 'a/b#S2');
      expect(step.stepDestination, '../other/c.md#scenario-9');
      expect(step.target!.label, 'a/b#S2');
    });

    test('the first after: line counts in any order', () {
      final steps = _read(['### 1. A', 'after: 9', 'step: a/b#S1', 'after: 1'])
          .steps;

      expect(steps.single.afterIndex, 1);
      expect(steps.single.afterValue, '9');
    });
  });

  group('skipped lines', () {
    test('a ### 1. line in a code fence is no step', () {
      final steps = _read(['### 1. A', '```', '### 2. B', '```', '### 3. C']);

      expect(_numbers(steps), ['1', '3']);
    });

    test('a step: line in a code fence is not read', () {
      final steps = _read(['### 1. A', '```', 'step: a/b#S1', '```']);

      expect(steps.steps.single.stepValue, isNull);
    });

    test('the lines of a scenario_copy block are skipped', () {
      final lines = [
        '### 1. A',
        'step: a/b#S1',
        '<!-- specstone:generated scenario_copy (do not edit) -->',
        '### 9. Inside',
        'step: x/y#S2',
        'after: 1',
        '<!-- specstone:generated end -->',
        '### 2. B',
      ];

      final skipped = _read(lines, blockKinds: {scenarioCopyKind});
      expect(_numbers(skipped), ['1', '2']);
      expect(skipped.steps.first.stepValue, 'a/b#S1');
      expect(skipped.steps.first.afterValue, isNull);

      final read = _read(lines);
      expect(_numbers(read), ['1', '9', '2']);
    });

    test('a steps body led by --- skips a pasted block between '
        'two --- lines', () {
      final lines = [
        '---',
        '### 1. A',
        'step: a/b#S1',
        '<!-- specstone:generated scenario_copy (do not edit) -->',
        '### 9. Inside',
        'step: x/y#S2',
        'after: 1',
        '<!-- specstone:generated end -->',
        '---',
        '### 2. B',
      ];

      final steps = _read(lines, blockKinds: {scenarioCopyKind});

      expect(_numbers(steps), ['1', '2']);
      expect(steps.steps.first.afterValue, isNull);
    });
  });
}
