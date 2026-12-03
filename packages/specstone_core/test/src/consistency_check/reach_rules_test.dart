// The test names and expected texts are plan literals kept as written.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';

import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/check_report.dart';
import 'package:specstone_core/src/consistency_check/check_run.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/consistency_check/reach_rules.dart';
import 'package:specstone_core/src/index_query/bundle.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart';
import '../../helpers/index_fixture.dart' show openSession;
import '../../helpers/shipped_pins.dart';
import '../../helpers/temp_tree.dart';

/// A new doc type `<id>` that sets no reach key.
String _type(String id, {String extra = ''}) =>
    'id: $id\ndescription: The $id doc.\npath: specs/$id/{slug}.md\n$extra';

Future<List<Finding>> _findings(
  Map<String, String> layers, {
  Map<String, String> packFiles = const {},
}) async {
  final project = await writeCheckProject(
    extra: {
      if (packFiles.isNotEmpty)
        '.specstone/config.yaml': '${shippedPinsConfig()}  acme: 1.2.0\n',
      for (final entry in layers.entries)
        '.specstone/templates/${entry.key}.yaml': entry.value,
    },
  );
  final home = await writeTree(packFiles);
  final session = ReadSession.open(
    templates: TemplateResolver(),
    workingDirectory: project,
    homeDirectory: home,
  );
  addTearDown(session.close);
  return undeclaredReachTypes(CheckContext(session)).toList();
}

void main() {
  test('a project doc type that declares no reach is one doc_type_reach_undeclared at line 1 of its layer file for the Owner', () async {
    final findings = await _findings({'x': _type('x')});

    expect(findings, hasLength(1));
    final finding = findings.single;
    expect(finding.kind, FindingKind.docTypeReachUndeclared);
    expect(finding.path, '.specstone/templates/x.yaml');
    expect(finding.line, 1);
    expect(finding.keys, {'type': 'x'});
    expect(finding.waitsFor, WaitsFor.owner);
    expect(
      finding.message,
      'doc type x declares no way into a bundle; set parent, bundle, a bundle_with field, or reach',
    );
    expect(finding.toJson()['kind'], 'doc_type_reach_undeclared');
  });

  group('a project doc type that declares reach by a key or by reach has no reach finding', () {
    final cases = {
      'parent': {'x': _type('x', extra: 'parent: feature\n')},
      'a named parent': {
        'x': _type('x'),
        'y': _type('y', extra: 'parent: x\n'),
      },
      'bundle': {'x': _type('x', extra: 'bundle: [implement]\n')},
      'bundle_with': {
        'x': _type(
          'x',
          extra: 'fields: [{id: r, type: doc_ref, bundle_with: true}]\n',
        ),
      },
      'reach link': {'x': _type('x', extra: 'reach: link\n')},
      'reach on_demand': {'x': _type('x', extra: 'reach: on_demand\n')},
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      test(key, () async {
        expect(await _findings(value), isEmpty);
      });
    }
  });

  test('a personal pack doc type with no reach is reported at its absolute path until a project layer takes it', () async {
    final packFiles = {
      '.specstone/packs/acme/pack.yaml':
          'name: acme\nversion: 1.2.0\nextends: software-tech\n',
      '.specstone/packs/acme/y.yaml': _type('y'),
    };
    final home = await writeTree(packFiles);
    final project = await writeCheckProject(
      extra: {
        '.specstone/config.yaml': '${shippedPinsConfig()}  acme: 1.2.0\n',
      },
    );
    final session = ReadSession.open(
      templates: TemplateResolver(),
      workingDirectory: project,
      homeDirectory: home,
    );
    addTearDown(session.close);

    final personal = undeclaredReachTypes(CheckContext(session)).toList();

    expect(personal, hasLength(1));
    final path = personal.single.path;
    expect(
      path,
      [
        home.path,
        '.specstone',
        'packs',
        'acme',
        'y.yaml',
      ].join(Platform.pathSeparator),
    );
    expect(File(path).isAbsolute, isTrue);

    final layered = await _findings({'y': _type('y')}, packFiles: packFiles);

    expect([for (final f in layered) f.path], ['.specstone/templates/y.yaml']);
  });

  group('doc_unreached', () {
    const unreachedMessage =
        "no doc a bundle picks links this doc; link it from the feature, story, FR, or spec doc that uses it, or set its doc type's reach to on_demand";
    const notePath = 'specs/notes/one.md';
    const note = '../../../../$notePath';

    String noteLayer({
      String reach = 'link',
      String extra = '',
      String points = '',
    }) =>
        'id: note\ndescription: A note.\npath: specs/notes/{slug}.md\nreach: $reach\n$extra'
        'sections:\n  - id: points\n    header: Points\n    prefix_id: NOTE-\n$points';

    const noteDoc =
        '# Note one\n\n## Points\n\n- **NOTE-1** First.\n- **NOTE-2** Second.\n';

    Map<String, String> noteFiles({
      String layer = '',
      Map<String, String> more = const {},
    }) => {
      '.specstone/templates/note.yaml': layer.isEmpty ? noteLayer() : layer,
      'docs/$notePath': noteDoc,
      ...more,
    };

    Map<String, String> storyLinking(String link) => doc(
      loginStory,
      '- **so that** I reach my work\n',
      '- **so that** I reach my work\n- See $link\n',
    );

    List<Finding> unreachedOf(CheckReport report) => [
      for (final f in report.findings)
        if (f.kind == FindingKind.docUnreached &&
            f.path.startsWith('specs/notes/'))
          f,
    ];

    Future<CheckReport> check(Map<String, String> extra) async =>
        checkOf(await writeCheckProject(extra: extra));

    test('a link-reach doc that no bundle doc links is one doc_unreached at line 1 for the Agent', () async {
      final found = unreachedOf(await check(noteFiles()));

      expect(found, hasLength(1));
      final finding = found.single;
      expect(finding.path, notePath);
      expect(finding.line, 1);
      expect(finding.waitsFor, WaitsFor.agent);
      expect(finding.keys, isEmpty);
      expect(finding.message, unreachedMessage);
      expect(finding.toJson()['kind'], 'doc_unreached');
    });

    group('a doc, section, item, or item-range link from a bundle doc reaches a link-reach doc', () {
      final links = {
        'doc': '[Note one]($note)',
        'section': '[Points]($note#points)',
        'item': '[NOTE-1]($note#points)',
        'item range': '[NOTE-1]($note#points) to [NOTE-2]($note#points)',
      };
      for (final MapEntry(:key, :value) in links.entries) {
        test(key, () async {
          final report = await check(noteFiles(more: storyLinking(value)));
          expect(unreachedOf(report), isEmpty);
        });
      }
    });

    group('a followed link reaches a link-reach doc whatever form the follow prints it in', () {
      final cases = {
        'a summary_for that leaves out the target type': (
          noteLayer(extra: 'summary_for: [feature]\n'),
          '[NOTE-1]($note#points)',
        ),
        'a section cut by summary_rows': (
          noteLayer(points: '    summary_rows: 1\n'),
          '[Points]($note#points)',
        ),
      };
      for (final MapEntry(:key, value: (layer, link)) in cases.entries) {
        test(key, () async {
          final report = await check(
            noteFiles(layer: layer, more: storyLinking(link)),
          );
          expect(unreachedOf(report), isEmpty);
        });
      }
    });

    group('a link from a link-reach or on-demand doc, or one to a missing anchor, leaves the doc unreached', () {
      final cases = {
        'a second link-reach doc': noteFiles(
          more: {
            'docs/specs/notes/two.md':
                '# Note two\n\n## Points\n\n- **NOTE-1** See [one](one.md)\n',
            ...storyLinking('[Note two](../../../../specs/notes/two.md)'),
          },
        ),
        'an on-demand doc': noteFiles(
          more: {
            '.specstone/templates/side.yaml': 'id: side\ndescription: A side doc.\npath: specs/side/{slug}.md\nreach: on_demand\n',
            'docs/specs/side/aside.md':
                '# Aside\n\nSee [Note one](../notes/one.md).\n',
          },
        ),
        'a missing anchor': noteFiles(
          more: storyLinking('[Gone]($note#no_such_section)'),
        ),
        'a title anchor': noteFiles(
          more: storyLinking('[Note one]($note#note-one)'),
        ),
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        test(key, () async {
          final found = unreachedOf(await check(value));
          expect([for (final f in found) f.path], [notePath]);
        });
      }
    });

    group(
      'a link that no bundle doc holds as a link leaves the doc unreached',
      () {
        final cases = {
          'a link inside a code fence': noteFiles(
            more: doc(
              loginStory,
              '- **so that** I reach my work\n',
              '- **so that** I reach my work\n\n```\n[Note one]($note)\n```\n',
            ),
          ),
          'a self link from the note': noteFiles(
            more: {
              'docs/$notePath': '# Note one\n\n## Points\n\n- **NOTE-1** First, see [one](one.md).\n- **NOTE-2** Second.\n',
            },
          ),
          'a link from an untyped file': noteFiles(
            more: {
              'docs/loose/aside.md':
                  '# Aside\n\nSee [Note one](../specs/notes/one.md).\n',
            },
          ),
        };
        for (final MapEntry(:key, :value) in cases.entries) {
          test(key, () async {
            final found = unreachedOf(await check(value));
            expect([for (final f in found) f.path], [notePath]);
          });
        }
      },
    );

    test('an on-demand doc that no bundle doc links has no reach finding and stays its own bundle target', () async {
      final project = await writeCheckProject(
        extra: noteFiles(layer: noteLayer(reach: 'on_demand')),
      );
      final session = openSession(project);
      addTearDown(session.close);
      final report = await runCheck(session);
      final index = CheckContext(session).index;
      final name = index.docs.firstWhere((d) => d.docPath == notePath).name;

      expect(unreachedOf(report), isEmpty);
      expect(
        pickBundle(
          index,
          [name],
          BundleMode.implement,
          noProject: false,
        ).docPaths,
        contains(notePath),
      );
    });
  });
}
