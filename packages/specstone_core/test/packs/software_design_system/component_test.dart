import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/index_query/bundle.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';
import '../../helpers/nested_fixture.dart';
import '../../helpers/pattern_findings.dart';
import '../../helpers/prd_core.dart';
import '../../helpers/software_design_system.dart';

const _groupDoc = 'specs/design_system/components/buttons/GROUP.md';
const _componentDoc =
    'specs/design_system/components/buttons/primary_button.md';
const _looseDoc = 'specs/design_system/components/loose_button.md';

const _requiredHeaders = [
  'Purpose',
  'When to use',
  'Props',
  'Examples',
  'Accessibility',
];

String _body({bool keyboard = false}) => [
  for (final header in _requiredHeaders.take(4))
    '## $header\n\nWrites one line.\n',
  if (keyboard) '## Keyboard\n\nPress Enter.\n',
  '## Accessibility\n\nMeets the bar.\n',
].join('\n');

String _component({
  String? lifecycle = 'stable',
  String? feature = 'login',
  List<String> designSource = const [],
  String? body,
}) =>
    '---\n${lifecycle == null ? '' : 'lifecycle: $lifecycle\n'}'
    '${feature == null ? '' : 'feature: $feature\n'}'
    '${designSource.isEmpty ? '' : 'design_source:\n'
              '${designSource.map((s) => '  - $s\n').join()}'}---\n\n'
    '# Primary button\n\n${body ?? _body()}';

const _group = '# Buttons\n\n## Purpose\n\nGroups the buttons.\n';

Future<List<String>> _findings(
  String component, {
  FindingKind? kind,
  String doc = _componentDoc,
}) async {
  final project = await writeCheckProject(
    extra: {
      '.specstone/config.yaml': softwareDesignSystemConfig(),
      'docs/$_groupDoc': _group,
      'docs/$doc': component,
    },
  );
  return spots(await checkOf(project, docPath: doc), kind);
}

void main() {
  group('component_group', () {
    late MergedDocType group;

    setUpAll(() async {
      group = prdCoreDocType(
        await resolveSoftwareDesignSystem(),
        'component_group',
      );
    });

    test('loads at its path with no parent, the built-in fields, and one '
        'required purpose section that summarizes', () {
      expect(group.pack, 'software-design-system');
      expect(group.path, 'specs/design_system/components/{slug}/GROUP.md');
      expect(group.parent, isNull);
      expectOwnFields(group, const []);
      expectSections(group, const [
        SectionSpec('purpose', 'Purpose', required: true),
      ]);
      expect(sectionOf(group, 'purpose').summary, isTrue);
    });
  });

  group('component', () {
    late MergedDocType component;

    setUpAll(() async {
      component = prdCoreDocType(
        await resolveSoftwareDesignSystem(),
        'component',
      );
    });

    test('loads at its path under the component_group parent', () {
      expect(component.pack, 'software-design-system');
      expect(component.path, 'specs/design_system/components/{slug}/{slug}.md');
      expect(component.parent, 'component_group');
      expect(component.isPerTarget, isFalse);
    });

    test('carries the lifecycle, feature, and design_source fields', () {
      expectOwnFields(component, const [
        FieldSpec(
          'lifecycle',
          FieldType.enumType,
          required: true,
          enumValues: ['beta', 'stable', 'deprecated'],
        ),
        FieldSpec(
          'feature',
          FieldType.docRef,
          required: true,
          docTypes: ['feature'],
        ),
        FieldSpec('design_source', FieldType.sourceRef, list: true),
      ]);
    });

    test('the design_source line names a design file or a link to a node in '
        'a design tool', () {
      expect(
        fieldOf(component, 'design_source').description,
        allOf(
          contains('design file'),
          contains('link to a node in a design tool'),
          contains('node-id'),
        ),
      );
    });

    test('the feature field joins inward in design and implement', () {
      expect(fieldOf(component, 'feature').bundleWith?.toJson(), [
        'design',
        'implement',
      ]);
    });

    test('the component guide lists its sections in the read order', () {
      expect(component.sections.map((s) => s.header), [
        'Purpose',
        'When to use',
        'Anatomy',
        'Variants',
        'States',
        'Specs',
        'Props',
        'Examples',
        'Keyboard',
        'Accessibility',
      ]);
      expect(sectionOf(component, 'purpose').summary, isTrue);
    });

    test('only anatomy, variants, states, specs, and keyboard are '
        'optional', () {
      final optional = [
        for (final section in component.sections)
          if (!section.required) section.id,
      ];
      expect(optional, ['anatomy', 'variants', 'states', 'specs', 'keyboard']);
      expect(component.sections, hasLength(10));
    });

    test('the anatomy guide links a part that is another component to that '
        "component's doc", () {
      expect(
        sectionOf(component, 'anatomy').description,
        allOf(
          contains(
            "a part that is another component links to that component's doc",
          ),
          contains('write this section when the component has two or more'),
        ),
      );
    });

    test('the variants guide asks for the combinations that exist when not '
        'every one does', () {
      expect(
        sectionOf(component, 'variants').description,
        allOf(
          contains(
            'when not every variant prop combination exists, state which do',
          ),
          contains(
            'write this section when the component has more than one look',
          ),
        ),
      );
    });

    test('the specs section asks for an element table and a size table of '
        'token names, written for a visible look', () {
      final specs = sectionOf(component, 'specs');
      expect(specs.header, 'Specs');
      expect(specs.required, isFalse);
      expect(
        specs.description,
        allOf(
          contains('element'),
          contains('variant or state'),
          contains('size'),
          contains('token name'),
          contains('when the component has a visible look'),
        ),
      );
    });
  });

  group('component join', () {
    test("a story's implement bundle joins each component pointing at its "
        'feature, and a story of another feature joins none', () async {
      final index = await nestedIndexWith({
        '.specstone/config.yaml': softwareDesignSystemConfig(),
        'docs/$_groupDoc': _group,
        'docs/$_componentDoc': _component(feature: 'shop/cart'),
      });

      Map<String, Object?> joined(String story) => pickBundle(
        index,
        [story],
        BundleMode.implement,
        noProject: false,
      ).linkedDocs;

      expect(joined('shop/cart/add_item'), contains(_componentDoc));
      expect(joined('shop/pay/card'), isNot(contains(_componentDoc)));
    });
  });

  group('component props lint', () {
    const rowsOutside = [
      '| size | integer | 3 |',
      '| label | string | |',
      '| onPressed | callback | |',
      '| mode | `enum` | |',
      '| gap | text, number | |',
    ];
    const rowsInside = [
      '| Prop | Type | Notes |',
      '|---|---|---|',
      '| :--- | :---: | ---: |',
      '| label | text | the caption |',
      '| count | number | |',
      '| busy | boolean | |',
      '| size | `choice` | small or large |',
      '| tap | on-tap | |',
      '| Type | text | a prop named Type |',
    ];

    Future<List<String>> flaggedProps(String body) => bannedLines(
      {
        '.specstone/config.yaml': softwareDesignSystemConfig(),
        'docs/$_groupDoc': _group,
        'docs/$_componentDoc': _component(body: body),
      },
      _componentDoc,
      'prop_type_value',
    );

    test('a type cell outside the five is prop_type_value, and a type of '
        'the five, the header and separator rows, a prose line, a fenced '
        'row, and a blank line give none', () async {
      final lines = await flaggedProps(
        '## Props\n\nProps hold one row per prop.\n\n'
        '${rowsInside.join('\n')}\n\n```\n| fenced | integer |\n```\n\n'
        '${rowsOutside.join('\n')}\n',
      );
      expect(lines, rowsOutside);
    });

    test('a table row of another section gives none', () async {
      final lines = await flaggedProps(
        '## Purpose\n\n| a | integer |\n\n## Props\n\n| label | text |\n\n'
        '## Examples\n\n| Scenario | Values |\n| default | label: Save |\n',
      );
      expect(lines, isEmpty);
    });

    test(
      'a table with Type in the third column flags its second cell',
      () async {
        final lines = await flaggedProps(
          '## Props\n\n| Prop | Description | Type |\n|---|---|---|\n'
          '| label | the caption | text |\n',
        );
        expect(lines, [
          '| Prop | Description | Type |',
          '| label | the caption | text |',
        ]);
      },
    );

    test('the props guide asks for the Prop, Type, Default, and Notes columns, '
        'a dash for no default, and each choice value', () async {
      final component = prdCoreDocType(
        await resolveSoftwareDesignSystem(),
        'component',
      );
      final description = sectionOf(component, 'props').description!;
      const typeLine =
          'Write one row per prop, its type one of `text`, `number`, '
          '`boolean`, `choice`, and `on-tap` in the second column.';
      expect(description, contains(typeLine));
      final after = description.substring(
        description.indexOf(typeLine) + typeLine.length,
      );
      expect(
        after,
        matches(RegExp(r'`Prop`[\s\S]*`Type`[\s\S]*`Default`[\s\S]*`Notes`')),
      );
      expect(after, contains('—'));
      expect(after, contains('every value it takes'));
    });

    test('a props table with or without a Default column gives no '
        'prop_type_value', () async {
      final lines = await flaggedProps(
        '## Props\n\n'
        '| Prop | Type | Default | Notes |\n'
        '|---|---|---|---|\n'
        '| label | text | — | the caption |\n'
        '| size | choice | medium | small, medium, or large |\n'
        '| gap | number | 16px | |\n'
        '| tint | text | #1A73E8 | |\n'
        '| busy | boolean | false | |\n\n'
        '| Prop | Type | Notes |\n'
        '|---|---|---|\n'
        '| tap | on-tap | |\n',
      );
      expect(lines, isEmpty);
    });

    test('the message reads the guide line', () async {
      final component = prdCoreDocType(
        await resolveSoftwareDesignSystem(),
        'component',
      );
      final entry = sectionOf(
        component,
        'props',
      ).bannedPatterns!.singleWhere((e) => e.id == 'prop_type_value');
      expect(
        entry.message,
        'prop type is not text, number, boolean, choice, or on-tap; guide '
        'line: Write one row per prop, its type one of `text`, `number`, '
        '`boolean`, `choice`, and `on-tap` in the second column.',
      );
    });
  });

  group('component specs lint', () {
    const tokenLink =
        '[color-primary-hover](../../foundations/TOKENS.md#color-primary-hover)';
    const linesClean = [
      '| container | default | color-primary |',
      '| container | hover | $tokenLink |',
      '| medium | space-16 | color-blue-500 |',
      '| raised | elevation-2 | |',
    ];
    const linesFlagged = [
      '| container | default | #1A73E8 |',
      '| label | default | `#fa0` |',
      '| medium | 16px | 1.5rem |',
      '| fade | 200ms | |',
    ];

    Future<List<String>> flaggedSpecs(String body) => bannedLines(
      {
        '.specstone/config.yaml': softwareDesignSystemConfig(),
        'docs/$_groupDoc': _group,
        'docs/$_componentDoc': _component(body: body),
      },
      _componentDoc,
      'token_value',
    );

    test('a hex color or a unit value in Specs is token_value, and a token '
        'name, a link to a token row, a fenced line, and a blank line give '
        'none', () async {
      final lines = await flaggedSpecs(
        '## Specs\n\n${linesClean.join('\n')}\n\n```\n#1A73E8\n16px\n```\n\n'
        '${linesFlagged.join('\n')}\n',
      );
      expect(lines, linesFlagged);
    });

    test('a unit-suffixed token name in Specs gives no token_value', () async {
      final lines = await flaggedSpecs(
        '## Specs\n\n| medium | size-16px | motion-200ms |\n'
        '| nudge | -0.5px | |\n',
      );
      expect(lines, ['| nudge | -0.5px | |']);
    });

    test('a hex color or a unit value in another section of a component is '
        'no token_value', () async {
      final lines = await flaggedSpecs(
        '## When to use\n\nUse at 16px and above.\n\n'
        '## Props\n\n| gap | number | 16px | the gap |\n'
        '| tint | text | #1A73E8 | the fill |\n\n'
        '## Examples\n\n| tinted | color: #1A73E8 |\n',
      );
      expect(lines, isEmpty);
    });

    test('the specs message reads the guide line', () async {
      final component = prdCoreDocType(
        await resolveSoftwareDesignSystem(),
        'component',
      );
      final entry = sectionOf(
        component,
        'specs',
      ).bannedPatterns!.singleWhere((e) => e.id == 'token_value');
      expect(
        entry.message,
        "token value in a component's specs; guide line: it names tokens and "
        'writes no token value',
      );
    });
  });

  group('component doc check', () {
    test('a complete component in its group, with or without Keyboard, gives '
        'no finding', () async {
      expect(await _findings(_component()), isEmpty);
      expect(await _findings(_component(body: _body(keyboard: true))), isEmpty);
    });

    test('a component with a Specs section of token-name tables gives no '
        'finding', () async {
      const specs =
          '## Specs\n\n'
          '| Element | Default | Hover |\n'
          '|---|---|---|\n'
          '| container | color-primary | color-primary-hover |\n\n'
          '| Size | Height | Padding |\n'
          '|---|---|---|\n'
          '| medium | size-40 | space-16 |\n\n';
      final body = _body().replaceFirst('## Props', '$specs## Props');
      expect(body, contains('## Specs'));

      expect(await _findings(_component(body: body)), isEmpty);
    });

    test(
      'a design_source link to a design-tool node gives no finding',
      () async {
        expect(
          await _findings(
            _component(
              designSource: [
                'https://www.figma.com/design/AbC123/Kit?node-id=12-34#frame',
              ],
            ),
          ),
          isEmpty,
        );
      },
    );

    test('a component with no feature is required_field_missing', () async {
      expect(
        await _findings(
          _component(feature: null),
          kind: FindingKind.requiredFieldMissing,
        ),
        ['$_componentDoc:1: required_field_missing'],
      );
    });

    test('a component with no Purpose section is required_section_missing '
        'for it', () async {
      final body = _body().replaceFirst(
        '## Purpose\n\nWrites one line.\n\n',
        '',
      );
      expect(body, isNot(contains('## Purpose')));

      final findings = await _findings(
        _component(body: body),
        kind: FindingKind.requiredSectionMissing,
      );

      expect(findings, ['$_componentDoc:1: required_section_missing']);
    });

    test('a feature that names no feature doc is doc_ref_unresolved', () async {
      expect(
        await _findings(
          _component(feature: 'checkout'),
          kind: FindingKind.docRefUnresolved,
        ),
        ['$_componentDoc:4: doc_ref_unresolved'],
      );
    });

    test('a lifecycle outside beta, stable, and deprecated is the enum '
        'fault', () async {
      expect(
        await _findings(
          _component(lifecycle: 'retired'),
          kind: FindingKind.fieldValueMismatch,
        ),
        ['$_componentDoc:3: field_value_mismatch'],
      );
    });

    test('a component outside a component group folder is untyped', () async {
      expect(
        await _findings(
          _component(),
          doc: _looseDoc,
          kind: FindingKind.untypedDoc,
        ),
        ['$_looseDoc:1: untyped_doc'],
      );
    });
  });
}
