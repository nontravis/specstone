@Tags(['integration'])
library;

import 'dart:io';

import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/posix_modes.dart';
import '../../helpers/temp_tree.dart';

void main() {
  test(
    'a listed personal pin whose pack.yaml cannot be read is pack_unreadable '
    'naming the file',
    () async {
      final home = await writeTree({
        '.specstone/packs/locked/pack.yaml': 'name: locked\nversion: 1.0.0\n',
      });
      final locked = File('${home.path}/.specstone/packs/locked/pack.yaml');
      expect(Process.runSync('chmod', ['000', locked.path]).exitCode, 0);
      addTearDown(() => Process.runSync('chmod', ['644', locked.path]));

      expect(
        () => TemplateResolver().resolveCarried(
          packNames: ['prd-core', 'locked'],
          homeDirectory: home,
        ),
        throwsA(
          isA<TemplateFault>()
              .having((fault) => fault.code, 'code', FaultCode.packUnreadable)
              .having((fault) => fault.exitStatus, 'exitStatus', 78)
              .having(
                (fault) => fault.file,
                'file',
                '~/.specstone/packs/locked/pack.yaml',
              ),
        ),
      );
    },
    skip: unreadablePathSkipReason(),
  );
}
