// The test titles are row and edge case names kept as written.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';

import 'package:specstone_core/src/index_query/bundle.dart';
import 'package:specstone_core/src/index_query/code_bundle.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';
import '../../helpers/index_fixture.dart';
import '../../helpers/shipped_pins.dart';
import '../../helpers/target_fixture.dart';

/// Returns the project-root code paths of the implement bundle of `login/email_login`
/// in [project], picked for [codeTarget].
Set<String> _pathsOfTarget(Directory project, {String? codeTarget}) {
  final session = openSession(project);
  addTearDown(session.close);
  return _pathsOf(
    session,
    pickBundle(
      session.index,
      ['login/email_login'],
      BundleMode.implement,
      noProject: false,
      codeTarget: codeTarget,
    ),
  );
}

Set<String> _pathsOf(ReadSession session, Bundle bundle) => bundleCodePaths(
  session.index,
  bundle,
  targets: session.project.targets,
  codeRootOf: session.project.codeRootOf,
);

void main() {
  test(
    'a code root of the project root keeps a record and covers path as written',
    () async {
      final paths = _pathsOfTarget(await writeCheckProject());

      expect(paths, containsAll(['app/lib/login.dart', 'app/lib']));
      expect(paths, isNot(contains('app/lib/login_test.dart')));
    },
  );

  test(
    'a code root of a subfolder prefixes each path with it, joined by /',
    () async {
      final paths = _pathsOfTarget(
        await writeCheckProject(
          extra: {
            '.specstone/config.yaml': '${shippedPinsConfig()}code_root: code\n',
            'code/app/lib/login.dart': 'class SignInPage {}\n',
          },
          without: {'app/lib/login.dart'},
        ),
      );

      expect(paths, containsAll(['code/app/lib/login.dart', 'code/app/lib']));
      expect(paths, isNot(contains('app/lib/login.dart')));
    },
  );

  test(
    'a root: project covers entry stays as written, beside no code root',
    () async {
      final project = await writeCheckProject(
        extra: {
          '.specstone/config.yaml': '${shippedPinsConfig()}code_root: code\n',
          'code/app/lib/login.dart': 'class SignInPage {}\n',
          'tools/run.sh': 'echo run\n',
          '.specstone/templates/toolset.yaml':
              'id: toolset\ndescription: Tools.\npath: ops/{slug}.md\n'
              'fields:\n  - id: covers\n    type: output_ref\n'
              '    list: true\n    pointer: prefix\n    root: project\n',
          'docs/ops/build.md': '---\ncovers:\n  - tools/\n---\n\n# Build\n',
        },
        without: {'app/lib/login.dart'},
      );
      final session = openSession(project);
      addTearDown(session.close);
      final bundle = pickCodeBundle(
        session.index,
        resolveCodePath(
          'tools/run.sh',
          workingDirectory: project,
          targets: session.project.targets,
          codeRootOf: session.project.codeRootOf,
          projectRoot: session.project.projectRoot,
          reachedFromProjectRoot: (path) =>
              projectRootMatch(session.index, path).isNotEmpty,
        ),
        BundleMode.implement,
        noProject: false,
      );

      expect(_pathsOf(session, bundle), contains('tools'));
      expect(_pathsOf(session, bundle), isNot(contains('code/tools')));
    },
  );

  test("with two targets a shared story's record path joins the bundle's code target root, a per-target doc its own root", () async {
    final project = await writeTwinProject(
      extra: {
        flutterRecord: twinRecordText.replaceFirst(
          "  - 'email_login:planned'\n",
          "  - 'email_login:planned'\nimplements:\n"
              "  - 'email_login:app/lib/login.dart:SignInPage'\n",
        ),
      },
    );

    final flutter = _pathsOfTarget(project, codeTarget: 'flutter');

    expect(flutter.where((path) => path.startsWith('jaspr_ws')), isEmpty);
    expect(flutter, contains('flutter_ws/app/lib'));
    expect(flutter, contains('flutter_ws/app/lib/login.dart'));
    expect(flutter, isNot(contains('app/lib/login.dart')));
  });
}
