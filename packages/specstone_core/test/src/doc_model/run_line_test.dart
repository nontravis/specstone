import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:test/test.dart';

void main() {
  test('runLine leads a command with the run prefix', () {
    expect(runLine('specstone check'), 'run: specstone check');
  });

  test('the builders name each command with its real values', () {
    expect(
      stampCommand('fr:login/check', 'S2', '1748c54f8ebd'),
      'specstone set fr:login/check --stamp S2=1748c54f8ebd',
    );
    expect(
      approveCommand('fr:login/check'),
      'specstone approve fr:login/check',
    );
    expect(
      formatCommand('prds/FEATURES.md'),
      'specstone format prds/FEATURES.md',
    );
  });

  test('a value holding a space or a shell character prints quoted', () {
    expect(shellWord('fr:login/check'), 'fr:login/check');
    expect(shellWord('prds/my doc.md'), "'prds/my doc.md'");
    expect(shellWord("it's"), r"'it'\''s'");
    expect(shellWord(''), "''");
    expect(shellWord('#123'), "'#123'");
    expect(shellWord('~root'), "'~root'");
    expect(shellWord('fr:a#E01'), 'fr:a#E01');
    expect(
      specstoneCommand(['set', '--remove-task', '#123']),
      "specstone set --remove-task '#123'",
    );
    expect(
      formatCommand('prds/my doc.md'),
      "specstone format 'prds/my doc.md'",
    );
    expect(
      stampCommand('fr:a b', 'S 2', '1748c54f8ebd'),
      "specstone set 'fr:a b' --stamp 'S 2=1748c54f8ebd'",
    );
    expect(approveCommand('a b'), "specstone approve 'a b'");
    expect(specstoneCommand(['check', 'a b']), "specstone check 'a b'");
  });
}
