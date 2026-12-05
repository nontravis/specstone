@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:specstone_core/src/index_query/index_store.dart'
    show specstoneGitignoreLines;
import 'package:specstone_core/src/rendering/build_output.dart';
import 'package:specstone_core/src/rendering/docs_project.dart';
import 'package:specstone_core/src/rendering/render_fault.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/fixture_doc_types.dart';
import '../../helpers/posix_modes.dart';

const _featureDir = 'docs/prds/features/f05_rendering';
const _feature = '# F-05\n\n## Feature name\n- **Human:** Rendering\n';

Future<(DocsProject, Directory)> _open(Map<String, String> files) async {
  final root = await fixtureProject(files);
  final project = DocsProject.open(
    templates: TemplateResolver(shippedFiles: fixturePackFiles()),
    workingDirectory: root,
    homeDirectory: null,
  );
  return (project, root);
}

Target _target(DocsProject project, Directory root, String? path) => project
    .resolveTarget(path, workingDirectory: root, defaultsToDocsRoot: true);

void main() {
  group('outputName', () {
    test('a folder target keeps its path under docs and '
        'gains the format extension', () async {
      final (project, root) = await _open({
        '$_featureDir/FEATURE.md': _feature,
      });

      expect(
        outputName(_target(project, root, _featureDir), OutputFormat.html),
        '$_featureDir.html',
      );
    });

    test('a file target keeps its .md', () async {
      final (project, root) = await _open({
        '$_featureDir/FEATURE.md': _feature,
      });

      expect(
        outputName(
          _target(project, root, '$_featureDir/FEATURE.md'),
          OutputFormat.html,
        ),
        '$_featureDir/FEATURE.md.html',
      );
    });

    test('the docs root is named docs', () async {
      final (project, root) = await _open({
        '$_featureDir/FEATURE.md': _feature,
      });

      expect(
        outputName(_target(project, root, 'docs'), OutputFormat.html),
        'docs.html',
      );
    });

    test('a file x.md and a folder x get two '
        'names', () async {
      final (project, root) = await _open({
        'docs/x.md': '# x\n',
        'docs/x/y.md': '# y\n',
      });

      expect(
        outputName(_target(project, root, 'docs/x.md'), OutputFormat.html),
        'docs/x.md.html',
      );
      expect(
        outputName(_target(project, root, 'docs/x'), OutputFormat.html),
        'docs/x.html',
      );
    });
  });

  group('defaultOutputFile', () {
    test('mirrors the target under .specstone/build', () async {
      final (project, root) = await _open({
        '$_featureDir/FEATURE.md': _feature,
      });
      final separator = Platform.pathSeparator;

      final file = defaultOutputFile(
        project,
        _target(project, root, _featureDir),
        OutputFormat.html,
      );

      expect(
        file.path,
        '${project.projectRoot.path}$separator.specstone${separator}build'
        '${separator}docs${separator}prds${separator}features'
        '${separator}f05_rendering.html',
      );
      expect(project.displayPath(file), '.specstone/build/$_featureDir.html');
    });
  });

  group('OutputFormat', () {
    test('wire value and extension are the name', () {
      expect(OutputFormat.html.name, 'html');
    });

    test('parse takes null and html, refuses the '
        'rest', () {
      expect(OutputFormat.parse(null), OutputFormat.html);
      expect(OutputFormat.parse('html'), OutputFormat.html);
      expect(
        () => OutputFormat.parse('pdf'),
        throwsA(
          isA<RenderFault>()
              .having((f) => f.code, 'code', RenderFaultCode.argumentInvalid)
              .having(
                (f) => f.message,
                'message',
                '--format takes html, not pdf',
              ),
        ),
      );
    });
  });

  group('BuildResult', () {
    test('toJson holds output and warnings', () {
      const result = BuildResult(output: 'a.html', warnings: ['w']);

      expect(result.toJson(), {
        'output': 'a.html',
        'warnings': ['w'],
      });
    });
  });

  group('writeBuildOutput', () {
    test('writes the bytes, creates missing parents, and leaves '
        'no temp file', () async {
      final root = await Directory.systemTemp.createTemp('specstone_out_');
      addTearDown(() => root.delete(recursive: true));
      final output = File('${root.path}/a/b/page.html');

      writeBuildOutput(output, utf8.encode('<p>é</p>'), displayPath: 'x');

      expect(output.readAsStringSync(), '<p>é</p>');
      final names = output.parent
          .listSync()
          .map((entity) => entity.uri.pathSegments.last)
          .toList();
      expect(names, ['page.html']);
    });

    test('a parent that is a file is output_not_writable '
        'with the display path', () async {
      final root = await Directory.systemTemp.createTemp('specstone_out_');
      addTearDown(() => root.delete(recursive: true));
      File('${root.path}/blocker').writeAsStringSync('x');

      expect(
        () => writeBuildOutput(
          File('${root.path}/blocker/x.html'),
          utf8.encode('x'),
          displayPath: 'blocker/x.html',
        ),
        throwsA(
          isA<RenderFault>()
              .having((f) => f.code, 'code', RenderFaultCode.outputNotWritable)
              .having(
                (f) => f.message,
                'message',
                'the output path is not writable',
              )
              .having((f) => f.file, 'file', 'blocker/x.html'),
        ),
      );
    });

    test('a write below .specstone/ gives .specstone/.gitignore its lines '
        'before the file', () async {
      final root = await Directory.systemTemp.createTemp('specstone_out_');
      addTearDown(() => root.delete(recursive: true));
      File('${root.path}/.specstone/config.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync('');
      final output = File('${root.path}/.specstone/reports/r.txt');

      writeBuildOutput(output, utf8.encode('r'), displayPath: 'x');

      expect(output.readAsStringSync(), 'r');
      expect(
        File('${root.path}/.specstone/.gitignore').readAsStringSync(),
        '${specstoneGitignoreLines.join('\n')}\n',
      );
    });

    test(
      'a read-only .specstone/.gitignore lacking a line refuses a write below '
      '.specstone/ and writes nothing',
      skip: unreadablePathSkipReason(),
      () async {
        final root = await Directory.systemTemp.createTemp('specstone_out_');
        addTearDown(() => root.delete(recursive: true));
        File('${root.path}/.specstone/config.yaml')
          ..createSync(recursive: true)
          ..writeAsStringSync('');
        final ignore = File('${root.path}/.specstone/.gitignore')
          ..writeAsStringSync('*.tmp\n');
        Process.runSync('chmod', ['444', ignore.path]);
        addTearDown(() => Process.runSync('chmod', ['644', ignore.path]));

        expect(
          () => writeBuildOutput(
            File('${root.path}/.specstone/reports/r.txt'),
            utf8.encode('r'),
            displayPath: '.specstone/reports/r.txt',
          ),
          throwsA(
            isA<IndexFault>()
                .having((f) => f.code, 'code', IndexFaultCode.indexNotWritable)
                .having((f) => f.exitStatus, 'exit', 73)
                .having(
                  (f) => f.message,
                  'message',
                  'cannot write .specstone/.gitignore; make it writable',
                ),
          ),
        );
        expect(
          Directory('${root.path}/.specstone/reports').existsSync(),
          isFalse,
        );
        expect(ignore.readAsStringSync(), '*.tmp\n');
      },
    );
  });

  group('requireOutputOutsideDocRoots', () {
    Future<(DocsProject, Directory)> project() =>
        _open({'$_featureDir/FEATURE.md': _feature});

    Matcher refusedWith(String message) => throwsA(
      isA<RenderFault>()
          .having((f) => f.code, 'code', RenderFaultCode.outputNotWritable)
          .having((f) => f.message, 'message', message)
          .having((f) => f.file, 'file', 'shown'),
    );

    test('refuses a path inside the docs root', () async {
      final (docs, root) = await project();
      expect(
        () => requireOutputOutsideDocRoots(
          docs,
          File('${root.path}/docs/prds/page.html'),
          displayPath: 'shown',
        ),
        refusedWith('the output path is inside the docs root'),
      );
    });

    test('refuses the records folder and a path below it', () async {
      final (docs, root) = await project();
      for (final path in [
        '.specstone/records',
        '.specstone/records/f01_login/IMPLEMENTATION.md',
        '.specstone/records/../records/x.html',
      ]) {
        expect(
          () => requireOutputOutsideDocRoots(
            docs,
            File('${root.path}/$path'),
            displayPath: 'shown',
          ),
          refusedWith('the output path is inside the records root'),
          reason: path,
        );
      }
    });

    test('accepts the default build folder and a sibling of the records '
        'folder', () async {
      final (docs, root) = await project();
      for (final path in [
        '.specstone/build/docs/page.html',
        '.specstone/records_old/x.html',
        'out/page.html',
      ]) {
        requireOutputOutsideDocRoots(
          docs,
          File('${root.path}/$path'),
          displayPath: 'shown',
        );
      }
    });
  });
}
