import 'package:specstone_core/src/index_query/get_docs.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';
import 'package:test/test.dart';

import '../../helpers/index_fixture.dart';
import '../../helpers/prd_core.dart';

void main() {
  late MergedDocType journey;
  setUpAll(() async {
    journey = prdCoreDocType(await resolvePrdCore(), 'journey');
  });

  test('journey has its path, no parent, two optional fields, '
      'three required sections, and its generators', () {
    expect(journey.path, 'prds/journeys/{slug}/JOURNEY.md');
    expect(journey.parent, isNull);
    expectOwnFields(journey, const [
      FieldSpec('persona', FieldType.docRef, list: true, docTypes: ['persona']),
      FieldSpec('confirmed', FieldType.string, list: true),
    ]);
    expectSections(journey, const [
      SectionSpec('goal', 'Goal', required: true),
      SectionSpec('flow', 'Flow', required: true),
      SectionSpec('steps', 'Steps', required: true),
    ]);
    expect(journey.generators, ['journey_flow', 'scenario_copy']);
  });

  test("a journey's Name is its slug", () {
    expect(
      docNameOf('prds/journeys/first_project_to_html/JOURNEY.md', journey),
      'first_project_to_html',
    );
  });

  test('goal carries its line cap', () {
    expect(sectionOf(journey, 'goal').maxLines, 1);
  });

  test('the steps guide names a step as <story identity>#S<N>', () {
    final steps = sectionOf(journey, 'steps');

    expect(steps.description, contains('`step: <story identity>#S<N>`'));
    expect(steps.template, contains('"step: <story identity>#S<N>" line'));
    expect(steps.description, isNot(contains(' S<N>')));
  });

  test('the steps guide gives the branch lines', () {
    final description = sectionOf(journey, 'steps').description;

    expect(
      description,
      stringContainsInOrder([
        'the step it follows, which for an alternate of step N is step N-1',
        '`### 3x`, an alternate of step 3, takes `after: 2`',
        '`then: <number>` names the step a branch goes on to',
        '`then: 4`',
        '`step:`, `after:`, and `then:` lines may come in any order',
      ]),
    );
  });

  test('a journey titled in words keeps its slug as its Name, and get reads '
      'it by that Name', () async {
    final index = await indexWith({
      'docs/prds/journeys/first_project_to_html/JOURNEY.md':
          '# First project to HTML\n\n## Goal\nShip a page.\n\n## Flow\n\n'
          '## Steps\n### 1. Open the page\nstep: login/email_login#S1\n',
    });

    expect(
      answerGet(index, ['journey:first_project_to_html']).text,
      matches(
        RegExp(
          '^==> journey:first_project_to_html@[0-9a-f]{12} · '
          r'prds/journeys/first_project_to_html/JOURNEY\.md <==\n',
        ),
      ),
    );
  });
}
