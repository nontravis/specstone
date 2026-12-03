import 'package:specstone_core/src/setup_migration/journey_step_refs_step.dart';
import 'package:test/test.dart';

String _refs(String lf) => withJourneyStepRefs(
  lf,
  header: 'Steps',
  blockKinds: const {'scenario_copy'},
);

String _journey(String steps) => '# Sign in\n\n## Goal\n\nGet in.\n\n$steps';

void main() {
  group('withJourneyStepRefs', () {
    test('journey_step_refs rewrites a bare spaced step value', () {
      final lf = _journey(
        '## Steps\n\n'
        '### 1. Add\n\nstep: shop/cart/add_item S1\n\n'
        '### 2. Again\n\nstep:   shop/cart/add_item S2  \nafter: 1\n',
      );

      expect(
        _refs(lf),
        _journey(
          '## Steps\n\n'
          '### 1. Add\n\nstep: shop/cart/add_item#S1\n\n'
          '### 2. Again\n\nstep:   shop/cart/add_item#S2  \nafter: 1\n',
        ),
      );
    });

    test('journey_step_refs rewrites the text of a step link format wrote '
        'and keeps its href', () {
      const href =
          '../../features/f01_shop/us01_add_item/USER_STORY.md'
          '#scenario-2--edge-case-2';
      final lf = _journey(
        '## Steps\n\n### 1. Add\n\n'
        'step: [shop/cart/add_item S2]($href)\n',
      );

      expect(
        _refs(lf),
        _journey(
          '## Steps\n\n### 1. Add\n\n'
          'step: [shop/cart/add_item#S2]($href)\n',
        ),
      );
    });

    test('journey_step_refs keeps a code span, a title, and an angle '
        'destination of a link as written', () {
      final lf = _journey(
        '## Steps\n\n'
        '### 1. A\n\nstep: [`shop/cart/add_item S1`](x.md#a "why")\n\n'
        '### 2. B\n\nstep: [shop/cart/add_item S2](<../x y.md#b>)\n',
      );

      expect(
        _refs(lf),
        _journey(
          '## Steps\n\n'
          '### 1. A\n\nstep: [`shop/cart/add_item#S1`](x.md#a "why")\n\n'
          '### 2. B\n\nstep: [shop/cart/add_item#S2](<../x y.md#b>)\n',
        ),
      );
    });

    test('journey_step_refs leaves a step that already reads, and every '
        'other line, as written', () {
      final lf = _journey(
        '## Steps\n\n'
        '### 1. Add\n\nstep: shop/cart/add_item#S1\n\n'
        '### 2. Link\n\nstep: [shop/cart/add_item#S2](a.md#b)\n\n'
        '### 3. Odd\n\nstep: not a target\n'
        'Prose with shop/cart/add_item S1 in it.\n\n'
        '## Notes\n\nstep: shop/cart/add_item S1\n',
      );

      expect(_refs(lf), lf);
    });

    test('journey_step_refs skips a fenced step line and a generated '
        'block, and rewrites only the first step: line of a step', () {
      const open = '<!-- specstone:generated scenario_copy (do not edit) -->';
      const close = '<!-- specstone:generated end -->';
      final lf = _journey(
        '## Steps\n\n'
        '### 1. Add\n\nstep: shop/cart/add_item S1\n'
        '$open\nstep: shop/cart/add_item S1\n$close\n\n'
        '### 2. Fenced\n\n```\nstep: shop/cart/add_item S1\n```\n'
        'step: shop/cart/add_item S2\nstep: shop/cart/add_item S3\n',
      );

      expect(
        _refs(lf),
        _journey(
          '## Steps\n\n'
          '### 1. Add\n\nstep: shop/cart/add_item#S1\n'
          '$open\nstep: shop/cart/add_item S1\n$close\n\n'
          '### 2. Fenced\n\n```\nstep: shop/cart/add_item S1\n```\n'
          'step: shop/cart/add_item#S2\nstep: shop/cart/add_item S3\n',
        ),
      );
    });

    test('journey_step_refs leaves a link whose raw text holds no label '
        'space as written', () {
      final lf = _journey('## Steps\n\n### 1. A\n\nstep: [`a](b S1`](x.md)\n');

      expect(_refs(lf), lf);
    });

    test('journey_step_refs keeps the frontmatter and a doc with no steps '
        'section as written', () {
      const withFront =
          '---\nconfirmed:\n  - shop/cart/add_item#S1 abc\n---\n\n'
          '# Sign in\n\n## Steps\n\n### 1. Add\n\nstep: shop/cart/add_item S1\n';

      expect(
        _refs(withFront),
        '---\nconfirmed:\n  - shop/cart/add_item#S1 abc\n---\n\n'
        '# Sign in\n\n## Steps\n\n### 1. Add\n\nstep: shop/cart/add_item#S1\n',
      );
      const none = '# Sign in\n\n## Goal\n\nstep: shop/cart/add_item S1\n';
      expect(_refs(none), none);
    });
  });
}
