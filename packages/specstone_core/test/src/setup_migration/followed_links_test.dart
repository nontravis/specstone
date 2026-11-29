// Test names stay one literal so `specstone check` finds them by exact text.
// ignore_for_file: lines_longer_than_80_chars

import 'package:specstone_core/src/setup_migration/followed_links.dart';
import 'package:specstone_core/src/setup_migration/heading_ledger.dart';
import 'package:specstone_core/src/setup_migration/merge_doc_step.dart';
import 'package:test/test.dart';

const _from = '# P\n\n## Moves\n\n## Steps\n';
const _toBefore = '# R\n\n## Goals\n';
const _toAfter = '# R\n\n## Goals\n\n## Procedure\n';

/// Returns the anchors after [fromPath] folded into [toPath].
FinalAnchors _foldedAnchors(String fromPath, String toPath) =>
    (HeadingLedger()..folded(
          fromPath: fromPath,
          fromLf: _from,
          toPath: toPath,
          toBefore: _toBefore,
          toAfter: _toAfter,
          groups: [
            [0, 1],
          ],
        ))
        .resolve({toPath: _toAfter});

/// Returns [lf], written in the doc at [docPath], after the link pass.
String _followed(String lf, String docPath, FinalAnchors anchors) =>
    followLinks(lf, docPath, anchors: anchors, folds: FoldedDocs()).lf;

void main() {
  group('followed links read across the docs and records roots', () {
    test('a record linking a docs doc folded elsewhere in the docs reaches it from the project root', () {
      final anchors = _foldedAnchors('prds/p.md', 'prds/r.md');

      expect(
        _followed(
          '[steps](../../../docs/prds/p.md#steps)\n',
          '.specstone/records/f01/IMPLEMENTATION.md',
          anchors,
        ),
        '[steps](../../../docs/prds/r.md#procedure)\n',
      );
    });

    test('a docs doc linking a record folded into another record reaches it into the records root', () {
      final anchors = _foldedAnchors(
        '.specstone/records/f01/P.md',
        '.specstone/records/f01/R.md',
      );

      expect(
        _followed(
          '[steps](../../.specstone/records/f01/P.md#steps)\n',
          'prds/x.md',
          anchors,
        ),
        '[steps](../../.specstone/records/f01/R.md#procedure)\n',
      );
    });
  });
}
