import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/read_answer.dart';
import 'package:specstone_core/src/journeys/journey_answers.dart';
import 'package:specstone_core/src/rendering/generated_blocks.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';
import '../../helpers/index_fixture.dart';
import '../../helpers/record_fixture.dart';
import '../../helpers/shipped_pins.dart';

const _slug = 'first_project_to_html';
const _journeyPath = 'docs/prds/journeys/$_slug/JOURNEY.md';
const _story = 'login/email_login';

String _scenario(int n) =>
    '### Scenario $n — [happy] Step $n\n- **Given** a$n\n- **When** b$n\n'
    '- **Then** c$n';

String _lines(int n) => switch (n) {
  1 => loginScenario1.substring(loginScenario1.indexOf('\n') + 1).trimLeft(),
  2 => loginScenario2.substring(loginScenario2.indexOf('\n') + 1).trimLeft(),
  _ => _scenario(n).substring(_scenario(n).indexOf('\n') + 1),
};

// The login story with scenarios 1 to 5; 1 and 2 are the fixture's own.
String _storyText() {
  final base = checkProjectFiles()['docs/$loginStory']!;
  return '$base\n${[for (var n = 3; n <= 5; n++) _scenario(n)].join('\n\n')}\n';
}

String _step(String number, int scenario, {String? after, String? then}) =>
    '### $number. Heading $number\nstep: $_story#S$scenario\n'
    '${after == null ? '' : 'after: $after\n'}'
    '${then == null ? '' : 'then: $then\n'}';

String _journey(List<String> steps, {String front = ''}) =>
    '$front# First project to html\n\n## Goal\nReach html.\n\n## Flow\n\n'
    '## Steps\n${steps.join('\n')}';

List<String> _mainAndBranch() => [
  for (var n = 1; n <= 5; n++) _step('$n', n),
  _step('3x', 3, after: '2'),
];

Future<ReadAnswer> _answer(
  List<String> steps, {
  required ReadAnswer Function(DocIndex index, String name) answer,
  String name = 'journey:$_slug',
  String front = '',
  Map<String, String> extra = const {},
  Set<String> without = const {},
}) async {
  final session = openSession(
    await writeCheckProject(
      without: without,
      extra: {
        'docs/$loginStory': _storyText(),
        _journeyPath: _journey(steps, front: front),
        ...extra,
      },
    ),
  );
  addTearDown(session.close);
  return answer(session.index, name);
}

Future<ReadAnswer> _paths(
  List<String> steps, {
  String name = 'journey:$_slug',
  String front = '',
  Map<String, String> extra = const {},
  Set<String> without = const {},
}) => _answer(
  steps,
  answer: answerJourneyPaths,
  name: name,
  front: front,
  extra: extra,
  without: without,
);

Future<ReadAnswer> _path(
  List<String> steps,
  String pathName, {
  String name = 'journey:$_slug',
}) => _answer(
  steps,
  answer: (index, name) => answerJourneyPath(index, name, pathName),
  name: name,
);

List<Map<String, Object?>> _pathsJson(ReadAnswer answer) {
  final journeys = answer.json['journeys']! as List<Object?>;
  final journey = journeys.single! as Map<String, Object?>;
  return [
    for (final path in journey['paths']! as List<Object?>)
      path! as Map<String, Object?>,
  ];
}

Future<ReadAnswer> _code(
  List<String> steps, {
  String name = 'journey:$_slug',
  String? codeTarget,
  Map<String, String> extra = const {},
}) => _answer(
  steps,
  answer: (index, name) =>
      answerJourneyCode(index, name, codeTarget: codeTarget),
  name: name,
  extra: extra,
);

const _recordLayer =
    'id: implementation\n'
    'description: One feature record per target.\n'
    'path: specs/f{nn}_{slug}/IMPLEMENTATION.md\n'
    'parent: feature\n'
    'per_target: true\n'
    'fields:\n'
    '  - id: statuses\n'
    '    type: record_status\n'
    '    list: true\n'
    '  - id: implements\n'
    '    type: output_ref\n'
    '    list: true\n'
    '    pointer: item_exact\n';

String _record({
  List<String> statuses = const [],
  List<String> code = const [],
}) {
  String list(String key, List<String> lines) => lines.isEmpty
      ? ''
      : '$key:\n${[for (final l in lines) '  - $l\n'].join()}';
  return '---\n${list('statuses', statuses)}${list('implements', code)}---\n\n'
      '# Record\n';
}

/// A project of one unnamed code target, its record holding [code].
Map<String, String> _oneTarget(
  List<String> code, {
  List<String> statuses = const [],
}) => {
  '.specstone/templates/implementation.yaml': _recordLayer,
  '.specstone/config.yaml': '${shippedPinsConfig()}code_root: app\n',
  'docs/specs/f01_login/IMPLEMENTATION.md': _record(
    statuses: statuses,
    code: code,
  ),
};

/// A project of the code targets `flutter` and `jaspr`, with the records of
/// each.
Map<String, String> _twoTargets({
  List<String> flutter = const [],
  List<String> flutterStatuses = const [],
  List<String> jaspr = const [],
  List<String> jasprStatuses = const [],
}) => {
  '.specstone/templates/implementation.yaml': _recordLayer,
  '.specstone/config.yaml':
      '${shippedPinsConfig()}targets:\n'
      '  flutter:\n    code_root: app\n'
      '  jaspr:\n    code_root: jaspr_lib\n',
  'jaspr_lib/.keep': '',
  'docs/specs/flutter/f01_login/IMPLEMENTATION.md': _record(
    statuses: flutterStatuses,
    code: flutter,
  ),
  'docs/specs/jaspr/f01_login/IMPLEMENTATION.md': _record(
    statuses: jasprStatuses,
    code: jaspr,
  ),
};

Matcher _refused(IndexFaultCode code, String message) => throwsA(
  isA<IndexFault>()
      .having((f) => f.code, 'code', code)
      .having((f) => f.message, 'message', message),
);

String _stepLine(String number, int scenario) =>
    '$number. Heading $number — $_story#S$scenario';

void main() {
  group('answerJourneyPaths', () {
    test('paths 5 and 3x print in that order '
        "with each step's scenario lines", () async {
      final answer = await _paths(_mainAndBranch());

      final text = answer.text;
      expect(
        text,
        startsWith(
          '==> journey:$_slug · prds/journeys/$_slug/JOURNEY.md <==\n'
          'specstone get journey:$_slug --path 5\n',
        ),
      );
      expect(
        text,
        contains(
          'specstone get journey:$_slug --path 5\n'
          '${_stepLine('1', 1)}\n${_lines(1)}\n'
          '${_stepLine('2', 2)}\n${_lines(2)}\n'
          '${_stepLine('3', 3)}\n${_lines(3)}\n'
          '${_stepLine('4', 4)}\n${_lines(4)}\n'
          '${_stepLine('5', 5)}\n${_lines(5)}\n'
          'specstone get journey:$_slug --path 3x\n'
          '${_stepLine('1', 1)}\n${_lines(1)}\n'
          '${_stepLine('2', 2)}\n${_lines(2)}\n'
          '${_stepLine('3x', 3)}\n${_lines(3)}\n',
        ),
      );
      expect('path '.allMatches(text), hasLength(2));
      expect(answer.warnings, isEmpty);
    });

    test('a pasted copy older than its story '
        "prints the story's lines", () async {
      final answer = await _paths([
        '### 1. Heading 1\nstep: $_story#S1\n',
        [
          generatedOpenMarker('scenario_copy'),
          'OLD COPY LINE',
          generatedEndMarker,
        ].join('\n'),
      ]);

      expect(answer.text, contains(_lines(1)));
      expect(answer.text, isNot(contains('OLD COPY LINE')));
    });

    test('a step naming a missing scenario prints its line '
        'alone and one warning', () async {
      final answer = await _paths([_step('1', 1), _step('2', 9)]);

      expect(answer.text, contains('${_stepLine('2', 9)}\n'));
      expect(
        answer.text.split('\n'),
        isNot(contains(_lines(9))),
        reason: 'no scenario lines for S9',
      );
      expect(answer.text, endsWith('${_stepLine('2', 9)}\n'));
      expect(answer.warnings, ['journey:$_slug: step 2 names no scenario']);
    });

    test('user_story:login/email_login is '
        'argument_invalid, exit 64', () async {
      await expectLater(
        _paths([_step('1', 1)], name: 'user_story:$_story'),
        _refused(
          IndexFaultCode.argumentInvalid,
          'user_story:$_story is not a journey; --paths reads journeys only',
        ),
      );
    });

    test('a bare name that also resolves to a persona is '
        'refused too', () async {
      await expectLater(
        _paths(
          [_step('1', 1)],
          name: _slug,
          extra: {'docs/prds/personas/$_slug/PERSONA.md': '# Same name\n'},
        ),
        throwsA(
          isA<IndexFault>().having(
            (f) => f.code,
            'code',
            IndexFaultCode.argumentInvalid,
          ),
        ),
      );
    });

    test(
      'twin journeys of one name print their DocPath in each heading',
      () async {
        final journey = _journey([_step('1', 1), _step('2', 2, after: '7')]);
        final answer = await _paths(
          [_step('1', 1)],
          extra: {
            '.specstone/config.yaml': twinConfig(),
            '.specstone/templates/journey.yaml':
                'id: journey\nper_target: true\n',
            'docs/prds/flutter/journeys/$_slug/JOURNEY.md': journey,
            'docs/prds/jaspr/journeys/$_slug/JOURNEY.md': journey,
            'flutter_ws/.keep': '',
            'jaspr_ws/.keep': '',
          },
          without: {_journeyPath},
        );

        expect(
          answer.text,
          contains(
            'specstone get prds/flutter/journeys/$_slug/JOURNEY.md --path 1\n',
          ),
        );
        expect(
          answer.text,
          contains(
            'specstone get prds/jaspr/journeys/$_slug/JOURNEY.md --path 1\n',
          ),
        );
        expect(
          answer.text,
          contains('prds/flutter/journeys/$_slug/JOURNEY.md no path\n'),
        );
        expect(
          answer.text,
          contains('prds/jaspr/journeys/$_slug/JOURNEY.md no path\n'),
        );
      },
    );

    test('a step on no path prints under no path, with a '
        'warning', () async {
      final answer = await _paths([_step('1', 1), _step('2', 2, after: '7')]);

      expect(
        answer.text,
        contains(
          'specstone get journey:$_slug --path 1\n'
          '${_stepLine('1', 1)}\n${_lines(1)}\n'
          'journey:$_slug no path\n${_stepLine('2', 2)}\n${_lines(2)}\n',
        ),
      );
      expect('path '.allMatches(answer.text), hasLength(1));
      expect(answer.warnings, [
        'journey:$_slug: step 2 follows no step above it, so it is on no path',
      ]);
    });

    test('a step that follows an off-path step is warned as '
        'such', () async {
      final answer = await _paths([
        _step('1', 1),
        _step('2', 2, after: '7'),
        _step('3', 3),
      ]);

      expect(answer.warnings, [
        'journey:$_slug: step 2 follows no step above it, so it is on no path',
        'journey:$_slug: step 3 follows step 2, which is on no path',
      ]);
    });

    test('a draft journey prints', () async {
      final answer = await _paths([
        _step('1', 1),
      ], front: '---\ndraft: true\n---\n\n');

      expect(answer.text, contains('specstone get journey:$_slug --path 1\n'));
    });

    test('a second ### 3. prints the paths and one '
        'warning naming 3', () async {
      final answer = await _paths([
        _step('1', 1),
        _step('3', 3),
        _step('3', 4),
      ]);

      expect(answer.text, contains('specstone get journey:$_slug --path 3\n'));
      expect(answer.warnings, [
        'journey:$_slug: step number 3 is written twice',
      ]);
    });

    test('--json holds journeys, paths with id, command, and '
        'steps, and warnings', () async {
      final answer = await _paths([_step('1', 1), _step('2', 9)]);

      expect(answer.json, {
        'journeys': [
          {
            'name': _slug,
            'path': 'prds/journeys/$_slug/JOURNEY.md',
            'paths': [
              {
                'id': '2',
                'command': 'specstone get journey:$_slug --path 2',
                'via': <String>[],
                'steps': [
                  {
                    'number': '1',
                    'heading': 'Heading 1',
                    'step': '$_story#S1',
                    'scenario': _lines(1),
                  },
                  {
                    'number': '2',
                    'heading': 'Heading 2',
                    'step': '$_story#S9',
                    'scenario': null,
                  },
                ],
              },
            ],
          },
        ],
      });
      expect(answer.warnings, ['journey:$_slug: step 2 names no scenario']);
    });

    test('--paths prints a step link as its value', () async {
      final answer = await _paths([
        '### 1. Heading 1\nstep: [$_story#S1](../../../docs/specs/other.md#scenario-2)\n',
      ]);

      expect(answer.text, contains('${_stepLine('1', 1)}\n${_lines(1)}\n'));
      expect(answer.text, isNot(contains('](')));
      final steps = _pathsJson(answer).single['steps']! as List<Object?>;
      expect((steps.single! as Map<String, Object?>)['step'], '$_story#S1');
      expect(answer.warnings, isEmpty);
    });

    List<String> viaBranch() => [
      for (var n = 1; n <= 5; n++) _step('$n', n),
      _step('2x', 2, after: '1', then: '3'),
    ];

    test('a then: path is named 5-via-2x', () async {
      final answer = await _paths(viaBranch());

      expect(
        answer.text,
        contains('specstone get journey:$_slug --path 5-via-2x\n'),
      );
      final paths = _pathsJson(answer);
      expect(
        paths[1]['command'],
        'specstone get journey:$_slug --path 5-via-2x',
      );
    });

    test('paths ending at one step print bare first', () async {
      final answer = await _paths(viaBranch());

      final bare = answer.text.indexOf(
        'specstone get journey:$_slug --path 5\n',
      );
      final via = answer.text.indexOf(
        'specstone get journey:$_slug --path 5-via-2x\n',
      );
      expect(bare, isNonNegative);
      expect(via, greaterThan(bare));
      expect(_pathsJson(answer).map((p) => p['command']), [
        'specstone get journey:$_slug --path 5',
        'specstone get journey:$_slug --path 5-via-2x',
      ]);
    });

    test('a dropped then: warns, in --json too', () async {
      final answer = await _paths([
        _step('1', 1),
        _step('2x', 2, after: '1', then: '3y'),
        _step('2y', 3, after: '1'),
        _step('3y', 4, after: '2y', then: '2x'),
        _step('4z', 5, after: '3y', then: '9'),
      ]);

      const unresolved = 'journey:$_slug: step 4z goes on to no step 9';
      final loops = [
        'journey:$_slug: step 2x goes on to step 3y, which closes a loop',
        'journey:$_slug: step 3y goes on to step 2x, which closes a loop',
      ];
      expect(answer.warnings, unorderedEquals([unresolved, ...loops]));
    });

    test('an empty then: warns with (empty) for its number', () async {
      final answer = await _paths([_step('1', 1), _step('2', 2, then: '')]);

      expect(answer.warnings, [
        'journey:$_slug: step 2 goes on to no step (empty)',
      ]);
    });

    test('--json gives each path its via list', () async {
      final answer = await _paths(viaBranch());

      final paths = _pathsJson(answer);
      expect(paths.map((p) => p['id']), ['5', '5']);
      expect(paths[0]['via'], <String>[]);
      expect(paths[1]['via'], ['2x']);
    });

    test('a path through two then: lines prints both via steps', () async {
      final answer = await _paths([
        for (var n = 1; n <= 4; n++) _step('$n', n),
        _step('2x', 2, after: '1', then: '3x'),
        _step('3x', 3, after: '9', then: '4'),
      ]);

      expect(
        answer.text,
        contains('specstone get journey:$_slug --path 4-via-2x-3x\n'),
      );
      final paths = _pathsJson(answer);
      expect(
        paths.last['command'],
        'specstone get journey:$_slug --path 4-via-2x-3x',
      );
      expect(paths.last['via'], ['2x', '3x']);
    });

    test('a lone then: path keeps its bare name', () async {
      final answer = await _paths([
        _step('1', 1),
        _step('2', 2),
        _step('3', 3),
        _step('4x', 4, after: '9'),
        _step('2x', 5, after: '1', then: '4x'),
      ]);

      expect(answer.text, contains('specstone get journey:$_slug --path 4x\n'));
      expect(answer.text, isNot(contains('path 4x via')));
      final paths = _pathsJson(answer);
      expect(paths.last['command'], 'specstone get journey:$_slug --path 4x');
      expect(paths.last['via'], ['2x']);
    });

    test('--json leaves out the no-path group, and warns', () async {
      final answer = await _paths([_step('1', 1), _step('2', 2, after: '7')]);

      final journeys = answer.json['journeys']! as List<Object?>;
      final paths =
          (journeys.single! as Map<String, Object?>)['paths']! as List<Object?>;
      expect(paths, hasLength(1));
      final path = paths.single! as Map<String, Object?>;
      expect(path['id'], '1');
      expect(path['steps']! as List<Object?>, hasLength(1));
      final text = answer.json.toString();
      expect(text, isNot(contains('no path')));
      expect(text, isNot(contains('Heading 2')));
      expect(answer.warnings, [
        'journey:$_slug: step 2 follows no step above it, so it is on no path',
      ]);
    });
  });

  group('answerJourneyPath', () {
    final steps = _mainAndBranch();
    final thenSteps = [...steps, _step('5x', 5, after: '4', then: '5')];

    test('--path 5 prints that path as --paths prints it', () async {
      final all = await _paths(steps);
      final one = await _path(steps, '5');

      final naming = all.text.substring(0, all.text.indexOf('\n') + 1);
      final start = all.text.indexOf('specstone get journey:$_slug --path 5\n');
      final next = all.text.indexOf('specstone get ', start + 1);
      expect(start, greaterThan(0));
      expect(one.text, '$naming${all.text.substring(start, next)}');
      expect(one.text, isNot(contains('no path')));
    });

    test('--path 5-via-5x prints the then: path', () async {
      final all = await _paths(thenSteps);
      final one = await _path(thenSteps, '5-via-5x');

      expect(
        one.text,
        contains('specstone get journey:$_slug --path 5-via-5x\n'),
      );
      expect('path '.allMatches(one.text), hasLength(1));
      expect(all.text, contains(one.text.split('\n').skip(1).join('\n')));
    });

    test('a path name the journey lacks is argument_invalid naming its '
        'paths', () async {
      await expectLater(
        _path(steps, '9'),
        _refused(
          IndexFaultCode.argumentInvalid,
          'journey:$_slug has no path 9; its paths: 5, 3x',
        ),
      );
    });

    test('--path --json holds one entry in paths', () async {
      final all = _pathsJson(await _paths(steps));
      final one = _pathsJson(await _path(steps, '3x'));

      expect(one, hasLength(1));
      expect(one.single, all.firstWhere((p) => p['id'] == '3x'));
    });

    test('a journey with no path names none', () async {
      await expectLater(
        _path(<String>[], '1'),
        _refused(
          IndexFaultCode.argumentInvalid,
          'journey:$_slug has no path 1; its paths: none',
        ),
      );
    });

    group('twin journeys', () {
      final twins = {
        '.specstone/config.yaml': twinConfig(),
        '.specstone/templates/journey.yaml': 'id: journey\nper_target: true\n',
        'docs/prds/flutter/journeys/$_slug/JOURNEY.md': _journey([
          _step('1', 1),
          _step('2', 2),
        ]),
        'docs/prds/jaspr/journeys/$_slug/JOURNEY.md': _journey([_step('1', 1)]),
        'flutter_ws/.keep': '',
        'jaspr_ws/.keep': '',
      };

      Future<ReadAnswer> twinPath(String pathName) => _answer(
        [_step('1', 1)],
        answer: (index, name) => answerJourneyPath(index, name, pathName),
        extra: twins,
        without: {_journeyPath},
      );

      test('print the twin that has the path and skip the other', () async {
        final answer = await twinPath('2');

        expect(
          answer.text,
          contains(
            'specstone get prds/flutter/journeys/$_slug/JOURNEY.md --path 2\n',
          ),
        );
        expect(answer.text, isNot(contains('jaspr')));
        expect(answer.json['journeys']! as List, hasLength(1));
      });

      test('a path no twin has is argument_invalid naming each', () async {
        await expectLater(
          twinPath('9'),
          _refused(
            IndexFaultCode.argumentInvalid,
            'prds/flutter/journeys/$_slug/JOURNEY.md has no path 9; '
            'its paths: 2; '
            'prds/jaspr/journeys/$_slug/JOURNEY.md has no path 9; '
            'its paths: 1',
          ),
        );
      });
    });

    test('a copied journey:<slug>@<hash> names the journey', () async {
      final plain = await _path(steps, '5');
      final hashed = await _path(
        steps,
        '5',
        name: 'journey:$_slug@0123456789ab',
      );

      expect(hashed.text, plain.text);
    });
  });

  group('answerJourneyCode', () {
    const storyCode = 'email_login:app/lib/login.dart:SignInPage';
    const frCode =
        'email_login/check_password:app/lib/login.dart:checkPassword';
    const storyEntry =
        '  user_story:$_story\n'
        '  - implements: app/lib/login.dart:SignInPage\n';
    const frName = 'login/email_login/check_password';
    final single = _oneTarget([storyCode, frCode]);

    test('a step naming S2 lists the '
        "story's entries and the FR traced from S2 only", () async {
      final answer = await _code([_step('1', 1), _step('2', 2)], extra: single);

      expect(
        answer.text,
        '==> journey:$_slug · prds/journeys/$_slug/JOURNEY.md <==\n'
        '${_stepLine('1', 1)}\n$storyEntry'
        '${_stepLine('2', 2)}\n$storyEntry'
        '  fr:$frName\n'
        '  - implements: app/lib/login.dart:checkPassword\n',
      );
      expect(answer.warnings, isEmpty);
    });

    test(
      'with no record doc type each step '
      'prints its FRs and - none, whatever the docs hold in implements',
      () async {
        final answer = await _code(
          [_step('1', 1), _step('2', 2)],
          extra: {
            '.specstone/config.yaml': shippedPinsConfig(['prd-core']),
          },
        );

        expect(
          answer.text,
          endsWith(
            '${_stepLine('1', 1)}\n  user_story:$_story\n  - none\n'
            '${_stepLine('2', 2)}\n  user_story:$_story\n  - none\n'
            '  fr:$frName\n  - none\n',
          ),
        );
        expect(answer.warnings, isEmpty);
      },
    );

    test('an FR traced from S2 and S4 is listed under '
        'each step naming either', () async {
      final answer = await _code(
        [_step('1', 2), _step('2', 4)],
        extra: {
          'docs/$loginFr': checkProjectFiles()['docs/$loginFr']!.replaceFirst(
            'traced_from:\n  - S2\n',
            'traced_from:\n  - S2\n  - S4\n',
          ),
        },
      );

      expect('  fr:$frName'.allMatches(answer.text), hasLength(2));
    });

    test(
      'FRs of a sibling story and of another feature '
      "tracing the step are listed after the story's own, in tree order",
      () async {
        String fr(String title, String entry) =>
            '---\ntraced_from:\n  - S1\n  - $entry\n---\n\n# $title\n\n'
            '## Statement\nThe system shall.\n';
        const sibling = 'docs/prds/features/f01_login/us02_reset_password';
        const other = 'docs/prds/features/f02_billing/us01_invoice';
        final answer = await _code(
          [_step('1', 2)],
          extra: {
            '$sibling/USER_STORY.md': '# Reset\n\n## Use Case\nReset.\n',
            '$sibling/fr01_send_link.md': fr('sendLink', '$_story#S2'),
            '$other/USER_STORY.md': '# Invoice\n\n## Use Case\nInvoice.\n',
            '$other/fr01_charge.md': fr('charge', '$_story#S2'),
          },
        );

        final order = [
          frName,
          'fr:login/reset_password/send_link',
          'fr:billing/invoice/charge',
        ].map(answer.text.indexOf).toList();
        expect(order, everyElement(isNonNegative));
        expect(order, [...order]..sort());
      },
    );

    test('an FR of a sibling story tracing the step prints its record '
        'code paths', () async {
      const sibling = 'docs/prds/features/f01_login/us02_reset_password';
      final answer = await _code(
        [_step('1', 2)],
        extra: {
          ..._oneTarget([
            storyCode,
            frCode,
            'reset_password/send_link:app/lib/reset.dart:sendLink 5d1e0c4b7a92',
          ]),
          '$sibling/USER_STORY.md': '# Reset\n\n## Use Case\nReset.\n',
          '$sibling/fr01_send_link.md':
              '---\ntraced_from:\n  - S1\n  - $_story#S2\n---\n\n'
              '# sendLink\n\n## Statement\nThe system shall.\n',
        },
      );

      expect(
        answer.text,
        endsWith(
          '  fr:$frName\n'
          '  - implements: app/lib/login.dart:checkPassword\n'
          '  fr:login/reset_password/send_link\n'
          '  - implements: app/lib/reset.dart:sendLink\n',
        ),
      );
    });

    test('a record code path naming a missing file '
        'prints as written', () async {
      final answer = await _code([
        _step('1', 1),
      ], extra: _oneTarget(['email_login:app/lib/missing.dart:Ghost']));

      expect(
        answer.text,
        contains('  - implements: app/lib/missing.dart:Ghost\n'),
      );
      expect(answer.warnings, isEmpty);
    });

    test('get feature:login --code is '
        'argument_invalid', () async {
      await expectLater(
        _code([_step('1', 1)], name: 'feature:login'),
        _refused(
          IndexFaultCode.argumentInvalid,
          'feature:login is not a journey; --code reads journeys only',
        ),
      );
    });

    test('a code listing of a step naming a missing '
        'story, or S9 of a five-scenario story, prints its line with no '
        'entries and a warning', () async {
      final answer = await _code([
        _step('1', 9),
        '### 2. Heading 2\nstep: nobody/home#S1\n',
      ]);

      expect(
        answer.text,
        endsWith(
          '${_stepLine('1', 9)}\n'
          '2. Heading 2 — nobody/home#S1\n',
        ),
      );
      expect(answer.warnings, [
        'journey:$_slug: step 1 names no scenario',
        'journey:$_slug: step 2 names no scenario',
      ]);
    });

    test('--json holds journeys with steps, story, and frs', () async {
      final answer = await _code([_step('2', 2)], extra: single);

      expect(answer.json, {
        'journeys': [
          {
            'name': _slug,
            'path': 'prds/journeys/$_slug/JOURNEY.md',
            'steps': [
              {
                'number': '2',
                'heading': 'Heading 2',
                'step': '$_story#S2',
                'story': {
                  'name': _story,
                  'implements': ['app/lib/login.dart:SignInPage'],
                },
                'frs': [
                  {
                    'name': frName,
                    'implements': ['app/lib/login.dart:checkPassword'],
                  },
                ],
              },
            ],
          },
        ],
      });
    });

    group('skips and a single named target', () {
      test('a skipped item holding paths prints skipped '
          'and gives [] in JSON', () async {
        final answer = await _code(
          [_step('1', 1)],
          extra: _twoTargets(
            flutter: [storyCode],
            flutterStatuses: ['email_login:skipped:no flutter'],
          ),
        );

        expect(
          answer.text,
          endsWith('  user_story:$_story\n  - flutter: skipped\n'),
        );
        final step =
            (((answer.json['journeys']! as List).single as Map)['steps']!
                        as List)
                    .single
                as Map;
        expect((step['story']! as Map)['implementsByTarget'], {
          'flutter': <String>[],
          'jaspr': <String>[],
        });
      });

      test('a skip of the whole feature skips its story '
          'and FRs in that target', () async {
        final answer = await _code(
          [_step('2', 2)],
          extra: _twoTargets(
            jaspr: [storyCode],
            jasprStatuses: [':skipped:no web'],
          ),
        );

        expect(
          answer.text,
          endsWith(
            '  user_story:$_story\n  - jaspr: skipped\n'
            '  fr:$frName\n  - jaspr: skipped\n',
          ),
        );
      });

      test('one named target prints with no target '
          'name, a skip as - skipped', () async {
        Map<String, String> one(List<String> statuses) => {
          '.specstone/templates/implementation.yaml': _recordLayer,
          '.specstone/config.yaml':
              '${shippedPinsConfig()}targets:\n'
              '  flutter:\n    code_root: app\n',
          'docs/specs/f01_login/IMPLEMENTATION.md': _record(
            statuses: statuses,
            code: [storyCode],
          ),
        };

        final plain = await _code([_step('1', 1)], extra: one([]));
        final skipped = await _code([
          _step('1', 1),
        ], extra: one(['email_login:skipped:no app']));

        expect(
          plain.text,
          endsWith('  - implements: app/lib/login.dart:SignInPage\n'),
        );
        expect(skipped.text, endsWith('  user_story:$_story\n  - skipped\n'));
      });
    });

    group('two code targets', () {
      final twin = _twoTargets(
        flutter: [storyCode, frCode],
        jaspr: ['email_login:jaspr_lib/web_login.dart:WebLogin'],
        jasprStatuses: ['email_login/check_password:skipped:no web check'],
      );

      test(
        'each story and FR lists its flutter code '
        'paths, then its jaspr ones; a skip reads <target>: skipped',
        () async {
          final answer = await _code([_step('2', 2)], extra: twin);

          expect(
            answer.text,
            endsWith(
              '${_stepLine('2', 2)}\n'
              '  user_story:$_story\n'
              '  - flutter: app/lib/login.dart:SignInPage\n'
              '  - jaspr: jaspr_lib/web_login.dart:WebLogin\n'
              '  fr:$frName\n'
              '  - flutter: app/lib/login.dart:checkPassword\n'
              '  - jaspr: skipped\n',
            ),
          );
        },
      );

      test('--target jaspr keeps the one target, printed '
          'with no target name', () async {
        final answer = await _code(
          [_step('2', 2)],
          extra: twin,
          codeTarget: 'jaspr',
        );

        expect(
          answer.text,
          endsWith(
            '${_stepLine('2', 2)}\n'
            '  user_story:$_story\n'
            '  - implements: jaspr_lib/web_login.dart:WebLogin\n'
            '  fr:$frName\n'
            '  - skipped\n',
          ),
        );
      });

      test('a target whose record holds no path prints '
          'nothing, and - none when no target holds one', () async {
        final answer = await _code([
          _step('1', 1),
        ], extra: _twoTargets(flutter: [storyCode]));
        final bare = await _code([_step('1', 1)], extra: _twoTargets());

        expect(
          answer.text,
          endsWith(
            '  user_story:$_story\n  - flutter: app/lib/login.dart:SignInPage\n',
          ),
        );
        expect(bare.text, endsWith('  user_story:$_story\n  - none\n'));
      });

      test(
        '--json holds implementsByTarget in targets: '
        'order in place of implements; --target brings implements back',
        () async {
          final both = await _code([_step('2', 2)], extra: twin);
          final jaspr = await _code(
            [_step('2', 2)],
            extra: twin,
            codeTarget: 'jaspr',
          );

          final step =
              (((both.json['journeys']! as List).single as Map)['steps']!
                          as List)
                      .single
                  as Map;
          expect(step['story'], {
            'name': _story,
            'implementsByTarget': {
              'flutter': ['app/lib/login.dart:SignInPage'],
              'jaspr': ['jaspr_lib/web_login.dart:WebLogin'],
            },
          });
          expect((step['frs']! as List).single, {
            'name': frName,
            'implementsByTarget': {
              'flutter': ['app/lib/login.dart:checkPassword'],
              'jaspr': <String>[],
            },
          });
          final one =
              (((jaspr.json['journeys']! as List).single as Map)['steps']!
                          as List)
                      .single
                  as Map;
          expect(one['story'], {
            'name': _story,
            'implements': ['jaspr_lib/web_login.dart:WebLogin'],
          });
        },
      );
    });
  });
}
