import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/finding.dart'
    show FindingKind;
import 'package:specstone_core/src/plan_hash.dart';
import 'package:specstone_core/src/release_version.dart';
import 'package:specstone_core/src/setup_migration/agent_files.dart';
import 'package:specstone_core/src/setup_migration/agent_targets.dart';
import 'package:specstone_core/src/setup_migration/migrate_fault.dart';
import 'package:specstone_core/src/setup_migration/models/agent_drift.dart';
import 'package:specstone_core/src/setup_migration/models/agent_write.dart';
import 'package:specstone_core/src/setup_migration/models/code_file.dart';
import 'package:specstone_core/src/setup_migration/models/rendered_file.dart'
    show AgentFolderGroup;
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart'
    show planSkillAndAgentFiles, skillAndAgentFileDrifts;
import 'package:specstone_core/src/templates/code_target.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:specstone_core/src/version.dart';
import 'package:specstone_test_support/specstone_test_support.dart';
import 'package:test/test.dart';

import '../../helpers/check_fixture.dart'
    show checkOf, goalDoc, spots, writeCheckProject;
import '../../helpers/record_fixture.dart';
import '../../helpers/shipped_pins.dart';
import '../../helpers/skill_files.dart';
import '../../helpers/temp_tree.dart';

const _agentMd = '.specstone/AGENT.md';
const _cursor = '.cursor/rules/specstone.mdc';
const _gitFile = 'gitdir: ../elsewhere/.git/worktrees/w\n';

/// The base folder of a fixture, canonical so paths compare on every platform.
///
/// Project files go under `proj/`; a second repository sits at `other/`.
Future<Directory> _base(Map<String, String> files) async {
  final base = await writeTree(files);
  return Directory(base.resolveSymbolicLinksSync());
}

Directory _at(Directory base, String path) => Directory(
  Directory.fromUri(base.uri.resolve(path)).path
      .replaceAll(RegExp(r'[\\/]$'), ''),
);

AgentFileInputs _inputs(
  Directory base, {
  List<String> code = const [],
  List<String> roots = const [],
  String cliVersion = specstoneVersion,
  List<AgentFolderGroup> groups = AgentFolderGroup.values,
}) => AgentFileInputs(
  projectRoot: _at(base, 'proj/'),
  cliVersion: cliVersion,
  codeRootFolders: [for (final folder in code) _at(base, folder)],
  agentFileRoots: roots,
  agentFileGroups: groups,
);

String _imports(String prefix) => importBlock(
  cliVersion: specstoneVersion,
  agentMdPath: '$prefix.specstone/AGENT.md',
  projectDocPath: '${prefix}docs/prds/PROJECT.md',
  goalDocPath: '${prefix}docs/prds/GOAL.md',
  featuresDocPath: '${prefix}docs/prds/FEATURES.md',
);

String _inline() => inlineBlock(cliVersion: specstoneVersion);

AgentWrite _writeAt(AgentWritePlan plan, String path) => [
  ...plan.rootWrites,
  ...plan.topWrites,
].singleWhere((write) => write.path == path);

/// The text of every skill and agent file under [prefix], keyed by path, as a
/// fixture that leaves a full run no skill or agent file to write.
Map<String, String> _skillFiles([String prefix = '']) => skillFileTexts(prefix);

/// The canonical path of [path] under the project of [base].
String _real(Directory base, String path) =>
    File.fromUri(_at(base, 'proj/').uri.resolve(path)).path;

List<String> _paths(AgentWritePlan plan) => [
  for (final write in [...plan.rootWrites, ...plan.topWrites]) write.path,
];

void _apply(Directory base, AgentWritePlan plan) {
  for (final write in [...plan.rootWrites, ...plan.topWrites]) {
    final file = File.fromUri(_at(base, 'proj/').uri.resolve(write.path));
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(utf8.encode(write.text));
  }
}

void main() {
  group('repositoryTopOf', () {
    test('the nearest folder above holding a .git folder', () async {
      final base = await _base({
        'other/.git/HEAD': 'ref\n',
        'other/lib/src/a.dart': '',
      });

      expect(
        repositoryTopOf(_at(base, 'other/lib/src/'))?.path,
        _at(base, 'other/').resolveSymbolicLinksSync(),
      );
      expect(
        repositoryTopOf(_at(base, 'other/'))?.path,
        _at(base, 'other/').resolveSymbolicLinksSync(),
      );
    });

    test('a .git file, as a worktree holds, marks the top', () async {
      final base = await _base({
        'other/.git': _gitFile,
        'other/lib/a.dart': '',
      });

      expect(
        repositoryTopOf(_at(base, 'other/lib/'))?.path,
        _at(base, 'other/').path,
      );
    });

    test('a folder inside no repository has no top', () async {
      final base = await _base({'free/lib/a.dart': ''});

      expect(repositoryTopOf(_at(base, 'free/lib/')), isNull);
    });

    test('a folder that is missing walks up from its parent', () async {
      final base = await _base({'other/.git/HEAD': 'ref\n'});

      expect(
        repositoryTopOf(_at(base, 'other/not/there/'))?.path,
        _at(base, 'other/').path,
      );
    });
  });

  group('agentFilesStampAfter', () {
    Map<String, String> settled(Map<String, String> extra) => {
      'proj/AGENTS.md': _inline(),
      'proj/.specstone/AGENT.md': agentMdText,
      for (final MapEntry(:key, :value) in _skillFiles().entries)
        'proj/$key': value,
      ...extra,
    };
    const staleBlock =
        '# Owner\n\n<!-- BEGIN specstone v1.0.0 -->\nold\n'
        '<!-- END specstone -->\n';
    final held = ReleaseVersion.tryParse('1.0.0');
    const nothingWritten = AgentWritePlan(
      rootWrites: [],
      topWrites: [],
      agentFileRoots: [],
      addedRoots: [],
      writeSet: {},
    );

    test('files that already match take the running Version, no byte '
        'changed', () async {
      final base = await _base(settled({}));
      final inputs = _inputs(base);

      final stamp = agentFilesStampAfter(
        inputs,
        planAgentWrites(inputs, full: false),
        current: held,
      );

      expect(stamp.toString(), specstoneVersion);
    });

    test('a stale block the plan rewrites ends current', () async {
      final base = await _base(settled({'proj/CLAUDE.md': staleBlock}));
      final inputs = _inputs(base);

      final stamp = agentFilesStampAfter(
        inputs,
        planAgentWrites(inputs, full: false),
        current: null,
      );

      expect(stamp.toString(), specstoneVersion);
    });

    test('a stamp above the running Version is kept', () async {
      final base = await _base(settled({}));
      final inputs = _inputs(base);
      final higher = ReleaseVersion.tryParse(versionAbove(specstoneVersion));

      expect(
        agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: higher,
        ),
        same(higher),
      );
    });

    test('a dev stamp above the running Version is kept', () async {
      final base = await _base(settled({}));
      final inputs = _inputs(base);
      final dev = ReleaseVersion.tryParse(
        '${versionAbove(specstoneVersion)}-dev.39',
      );

      expect(
        agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: dev,
        ),
        same(dev),
      );
    });

    test(
      'a dev stamp of the next line gives way to the running Version',
      () async {
        final base = await _base(settled({}));
        final inputs = _inputs(base);
        final dev = ReleaseVersion.tryParse(devOfNextLine(specstoneVersion));

        expect(
          agentFilesStampAfter(
            inputs,
            planAgentWrites(inputs, full: false),
            current: dev,
          ),
          same(runningVersion),
        );
      },
      skip: skipUnlessFullRelease(specstoneVersion),
    );

    test('a stale block the plan leaves keeps the stamp as it was', () async {
      final base = await _base(settled({'proj/CLAUDE.md': staleBlock}));
      final inputs = _inputs(base);

      expect(
        agentFilesStampAfter(inputs, nothingWritten, current: held),
        same(held),
      );
      expect(
        agentFilesStampAfter(inputs, nothingWritten, current: null),
        isNull,
      );
    });

    test('a skill file the plan trashes ends current, one it leaves does '
        'not', () async {
      final base = await _base(
        settled({'proj/.claude/skills/specstone-old/SKILL.md': 'old\n'}),
      );
      final inputs = _inputs(base);

      expect(
        agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: held,
        ).toString(),
        specstoneVersion,
      );
      expect(
        agentFilesStampAfter(inputs, nothingWritten, current: held),
        same(held),
      );
    });

    test('an unlisted top the plan lists ends current, one it leaves does '
        'not', () async {
      final base = await _base(
        settled({
          'proj/other/.git/HEAD': 'ref\n',
          'proj/other/AGENTS.md': 'Owner\n',
        }),
      );
      final inputs = _inputs(base, code: ['proj/other/']);

      expect(
        agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: held,
        ).toString(),
        specstoneVersion,
      );
      expect(
        agentFilesStampAfter(inputs, nothingWritten, current: held),
        same(held),
      );
    });
  });

  group('a listed top whose skills folder links to the root skills', () {
    Future<Directory> linkedTop() async {
      final base = await _base({
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
        'proj/vendor/.git/HEAD': 'ref\n',
        'proj/vendor/lib/a': '',
        for (final MapEntry(:key, :value) in _skillFiles().entries)
          'proj/$key': value,
      });
      Link(_at(base, 'proj/vendor/.claude/skills').path)
          .createSync('../../.claude/skills', recursive: true);
      final settle = _inputs(
        base,
        code: ['proj/vendor/lib/'],
        roots: ['vendor'],
      );
      _apply(base, planAgentWrites(settle, full: true));
      File(_at(base, 'proj/.claude/skills/specstone-old/SKILL.md').path)
          .createSync(recursive: true);
      return base;
    }

    AgentFileInputs inputsOf(Directory base) =>
        _inputs(base, code: ['proj/vendor/lib/'], roots: ['vendor']);

    test(
      'an unshipped file there ends current once the plan trashes it',
      () async {
        final base = await linkedTop();
        final inputs = inputsOf(base);

        final stamp = agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: ReleaseVersion.tryParse('1.0.0'),
        );

        expect(stamp.toString(), specstoneVersion);
      },
      skip: Platform.isWindows ? 'symbolic links need a privilege' : null,
    );

    test('the drift list names that file once, at the root path', () async {
      final base = await linkedTop();

      final drifts = skillAndAgentFileDrifts(inputsOf(base));

      expect(
        [for (final drift in drifts) drift.path],
        ['.claude/skills/specstone-old'],
      );
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);
  });

  group('repository tops', () {
    test(
      'a top whose folder name Windows would trim is left '
      'out, so no agent_file_roots entry the config refuses is built',
      () async {
        final base = await _base({
          'proj/vendor /.git/HEAD': 'ref\n',
          'proj/vendor /lib/a': '',
        });

        final plan = planAgentWrites(
          _inputs(base, code: ['proj/vendor /lib/']),
          full: true,
        );

        expect(plan.addedRoots, isEmpty);
        expect(plan.agentFileRoots, isEmpty);
        expect(_paths(plan), isNot(contains('vendor /AGENTS.md')));
      },
      skip: Platform.isWindows ? 'Windows cannot hold such a name' : null,
    );
  });

  group('AgentWritePlan.writeSet', () {
    test('the canonical path of each write the plan lists, all '
        'inside the project root, and none of a top outside it', () async {
      final base = await _base({
        'proj/vendor/.git/HEAD': 'ref\n',
        'proj/vendor/lib/a': '',
        'other/.git/HEAD': 'ref\n',
        'other/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/vendor/lib/', 'other/lib/']),
        full: true,
      );

      expect(plan.writeSet, {
        File.fromUri(_at(base, 'proj/').uri.resolve(_agentMd)).path,
        File.fromUri(_at(base, 'proj/').uri.resolve('AGENTS.md')).path,
        File.fromUri(_at(base, 'proj/vendor/').uri.resolve('AGENTS.md')).path,
        for (final path in [...skillPaths(), ...skillPaths('vendor/')])
          File.fromUri(_at(base, 'proj/').uri.resolve(path)).path,
      });
    });
  });

  group('AgentWritePlan.trash', () {
    Map<String, String> settled(Map<String, String> extra) => {
      'proj/AGENTS.md': _inline(),
      'proj/.specstone/AGENT.md': agentMdText,
      for (final MapEntry(:key, :value) in _skillFiles().entries)
        'proj/$key': value,
      ...extra,
    };

    test('an unshipped entry is listed, counted on the line, and keeps the '
        'plan from being empty', () async {
      final base = await _base(
        settled({'proj/.claude/skills/specstone-old/SKILL.md': 'old\n'}),
      );

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, ['.claude/skills/specstone-old']);
      expect(plan.trashFiles, ['.claude/skills/specstone-old/SKILL.md']);
      expect(_paths(plan), isEmpty);
      expect(plan.line, 'agent files: 1 files');
      expect(plan.isEmpty, isFalse);
    });

    test('an unshipped folder counts each file under it once', () async {
      final base = await _base(
        settled({
          'proj/.claude/skills/specstone-old/SKILL.md': 'old\n',
          'proj/.claude/skills/specstone-old/references/more.md': 'old\n',
          'proj/.claude/skills/specstone-old/references/less.md': 'old\n',
        }),
      );

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, ['.claude/skills/specstone-old']);
      expect(plan.trashFiles, [
        '.claude/skills/specstone-old/SKILL.md',
        '.claude/skills/specstone-old/references/less.md',
        '.claude/skills/specstone-old/references/more.md',
      ]);
      expect(plan.line, 'agent files: 3 files');
      expect(plan.listed, plan.trashFiles);
    });

    test('an entry holding a repository folder is left out of the trash and '
        'named', () async {
      final base = await _base(
        settled({
          'proj/.claude/skills/specstone-old/SKILL.md': 'old\n',
          'proj/.claude/skills/specstone-old/.git/HEAD': 'ref\n',
          'proj/.claude/skills/specstone-old/.git/objects/ab/cd': 'x\n',
        }),
      );

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, isEmpty);
      expect(plan.writeSet, isEmpty);
      expect(plan.skipped, [
        '.claude/skills/specstone-old lies under .git; left as it is',
      ]);
      expect(plan.line, '');
    });

    test('the write set holds the place of each entry it moves', () async {
      final base = await _base(
        settled({'proj/.claude/skills/specstone-old/SKILL.md': 'old\n'}),
      );

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.writeSet, {_real(base, '.claude/skills/specstone-old')});
    });

    test('two links to one folder are two entries, both listed', () async {
      final base = await _base(settled({'proj/shared/SKILL.md': 'shared\n'}));
      for (final name in ['specstone-a', 'specstone-b']) {
        Link(_at(base, 'proj/.claude/skills/$name').path)
            .createSync('../../shared');
      }

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, [
        '.claude/skills/specstone-a',
        '.claude/skills/specstone-b',
      ]);
      expect(plan.trashFiles, plan.trash);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a plan with nothing to trash has an empty trash', () async {
      final base = await _base(settled({}));

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, isEmpty);
      expect(plan.isEmpty, isTrue);
    });

    test('a linked skill folder lists the same unshipped entry once', () async {
      final base = await _base(
        settled({'proj/.claude/skills/specstone-old/SKILL.md': 'old\n'}),
      );
      final shared = _at(base, 'proj/.agents/skills')
        ..deleteSync(recursive: true);
      Link(shared.path).createSync('../.claude/skills');

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.trash, ['.claude/skills/specstone-old']);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);
  });

  group('codeRootFolders', () {
    test('the code root and each entry under it, once', () async {
      final base = await _base({'proj/lib/a.dart': ''});

      final folders = codeRootFolders(
        _at(base, 'proj/'),
        codeRoot: '.',
        codeEntries: ['lib/', 'lib', 'apps/web/'],
      );

      expect(
        [for (final folder in folders) folder.path],
        [
          _at(base, 'proj/').path,
          _at(base, 'proj/lib/').path,
          _at(base, 'proj/apps/web/').path,
        ],
      );
    });

    test('an entry that is no relative / path names no folder, '
        'so a drive letter does not throw and a backslash does not climb '
        'out of the project', () async {
      final base = await _base({'proj/lib/a.dart': '', 'shared/a.dart': ''});

      final folders = codeRootFolders(
        _at(base, 'proj/'),
        codeRoot: '.',
        codeEntries: [r'..\shared\', 'C:/x/', '/abs/', 'lib ', 'lib/'],
      );

      expect(
        [for (final folder in folders) folder.path],
        [_at(base, 'proj/').path, _at(base, 'proj/lib/').path],
      );
    });

    test('a code root outside the project reads from there', () async {
      final base = await _base({'other/lib/a.dart': ''});

      final folders = codeRootFolders(
        _at(base, 'proj/'),
        codeRoot: '../other',
        codeEntries: ['lib/'],
      );

      expect(
        [for (final folder in folders) folder.path],
        [_at(base, 'other/').path, _at(base, 'other/lib/').path],
      );
    });
  });

  group('codeFoldersOf', () {
    List<String> paths(List<Directory> folders) => [
      for (final folder in folders) folder.path,
    ];

    test('each target code root and each code root of its tech '
        'stack doc, read from that target root', () async {
      final base = await _base({
        'proj/.specstone/config.yaml': twinConfig(),
        'proj/docs/specs/flutter/TECH_STACK.md':
            '---\ncode:\n  - vendor/\n---\n# Tech stack\n',
        'proj/docs/specs/jaspr/TECH_STACK.md':
            '---\ncode:\n  - extra/\n---\n# Tech stack\n',
        'proj/flutter_ws/vendor/.git/HEAD': 'ref\n',
        'proj/jaspr_ws/extra/.git/HEAD': 'ref\n',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );

      final folders = codeFoldersOf(
        _at(base, 'proj/'),
        set,
        targets: const [
          CodeTarget('flutter', codeRoot: 'flutter_ws'),
          CodeTarget('jaspr', codeRoot: 'jaspr_ws'),
        ],
      );

      expect(paths(folders), [
        _at(base, 'proj/flutter_ws/').path,
        _at(base, 'proj/flutter_ws/vendor/').path,
        _at(base, 'proj/jaspr_ws/').path,
        _at(base, 'proj/jaspr_ws/extra/').path,
      ]);
    });

    test('two targets in two repositories each take their own '
        'agent file, and a second run changes nothing', () async {
      final base = await _base({
        'proj/stratum_ui/.git/HEAD': 'ref\n',
        'proj/jaspr-stratum-ui/.git/HEAD': 'ref\n',
        'proj/.keep': '',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );
      final inputs = AgentFileInputs(
        projectRoot: _at(base, 'proj/'),
        cliVersion: specstoneVersion,
        codeRootFolders: codeFoldersOf(
          _at(base, 'proj/'),
          set,
          targets: const [
            CodeTarget('flutter', codeRoot: 'stratum_ui'),
            CodeTarget('jaspr', codeRoot: 'jaspr-stratum-ui'),
          ],
        ),
        agentFileRoots: const [],
        agentFileGroups: AgentFolderGroup.values,
      );

      final plan = planAgentWrites(inputs, full: true);

      expect(_paths(plan), [
        _agentMd,
        'AGENTS.md',
        ...skillPaths(),
        'jaspr-stratum-ui/AGENTS.md',
        'stratum_ui/AGENTS.md',
        ...skillPaths('jaspr-stratum-ui/'),
        ...skillPaths('stratum_ui/'),
      ]);
      expect(plan.addedRoots, ['jaspr-stratum-ui', 'stratum_ui']);
    });

    test('two target roots in one repository yield one agent '
        'file', () async {
      final base = await _base({
        'proj/mono/.git/HEAD': 'ref\n',
        'proj/mono/flutter/a.dart': '',
        'proj/mono/jaspr/a.dart': '',
        'proj/.keep': '',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );
      final inputs = AgentFileInputs(
        projectRoot: _at(base, 'proj/'),
        cliVersion: specstoneVersion,
        codeRootFolders: codeFoldersOf(
          _at(base, 'proj/'),
          set,
          targets: const [
            CodeTarget('flutter', codeRoot: 'mono/flutter'),
            CodeTarget('jaspr', codeRoot: 'mono/jaspr'),
          ],
        ),
        agentFileRoots: const [],
        agentFileGroups: AgentFolderGroup.values,
      );

      final plan = planAgentWrites(inputs, full: true);

      expect(_paths(plan), [
        _agentMd,
        'AGENTS.md',
        ...skillPaths(),
        'mono/AGENTS.md',
        ...skillPaths('mono/'),
      ]);
      expect(plan.addedRoots, ['mono']);
    });

    test(
      'a tech stack still at its one-target path gives its '
      'code roots to the first target, where the tree move puts it',
      () async {
        final base = await _base({
          'proj/.specstone/config.yaml': twinConfig(),
          'proj/docs/specs/TECH_STACK.md':
              '---\ncode:\n  - packages/sub/\n---\n# Tech stack\n',
          'proj/flutter_ws/packages/sub/.git/HEAD': 'ref\n',
        });
        final set = TemplateResolver().resolve(
          workingDirectory: _at(base, 'proj/'),
          homeDirectory: null,
        );

        final folders = codeFoldersOf(
          _at(base, 'proj/'),
          set,
          targets: const [
            CodeTarget('flutter', codeRoot: 'flutter_ws'),
            CodeTarget('jaspr', codeRoot: 'jaspr_ws'),
          ],
        );

        expect(paths(folders), [
          _at(base, 'proj/flutter_ws/').path,
          _at(base, 'proj/flutter_ws/packages/sub/').path,
          _at(base, 'proj/jaspr_ws/').path,
        ]);
      },
    );

    test('a shared doc entry counts for no target when the '
        'project lists two', () async {
      final base = await _base({
        'proj/.specstone/config.yaml': shippedPinsConfig(),
        'proj/.specstone/templates/tech_stack.yaml':
            'id: tech_stack\nper_target: false\n',
        'proj/docs/specs/TECH_STACK.md':
            '---\ncode:\n  - vendor/\n---\n# Tech stack\n',
        'proj/flutter_ws/vendor/.git/HEAD': 'ref\n',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );

      final folders = codeFoldersOf(
        _at(base, 'proj/'),
        set,
        targets: const [
          CodeTarget('flutter', codeRoot: 'flutter_ws'),
          CodeTarget('jaspr', codeRoot: 'jaspr_ws'),
        ],
      );

      expect(paths(folders), [
        _at(base, 'proj/flutter_ws/').path,
        _at(base, 'proj/jaspr_ws/').path,
      ]);
    });

    test('with no targets the one code root and the shared tech '
        'stack entries find the tops they found before', () async {
      final base = await _base({
        'proj/.specstone/config.yaml': shippedPinsConfig(),
        'proj/docs/specs/TECH_STACK.md':
            '---\ncode:\n  - vendor/\n---\n# Tech stack\n',
        'proj/lib/a.dart': '',
        'proj/lib/vendor/.git/HEAD': 'ref\n',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );

      final folders = codeFoldersOf(
        _at(base, 'proj/'),
        set,
        targets: const [CodeTarget(null, codeRoot: 'lib')],
      );

      expect(paths(folders), [
        _at(base, 'proj/lib/').path,
        _at(base, 'proj/lib/vendor/').path,
      ]);
    });
  });

  group('codeFilesOf', () {
    List<String> listed(List<CodeFile> files) => [
      for (final file in files) '${file.root.path}|${file.path}',
    ];

    Future<List<CodeFile>> filesOf(Directory base, List<CodeTarget> targets) {
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );
      return Future.value(
        codeFilesOf(_at(base, 'proj/'), set, targets: targets),
      );
    }

    test('each target lists the files of its own tech stack '
        'entries from its own root', () async {
      final base = await _base({
        'proj/.specstone/config.yaml': twinConfig(),
        'proj/docs/specs/flutter/TECH_STACK.md':
            '---\ncode:\n  - lib/\n---\n# Tech stack\n',
        'proj/docs/specs/jaspr/TECH_STACK.md':
            '---\ncode:\n  - web/\n---\n# Tech stack\n',
        'proj/flutter_ws/lib/a.dart': '',
        'proj/flutter_ws/web/skipped.dart': '',
        'proj/jaspr_ws/web/b.dart': '',
        'proj/jaspr_ws/lib/skipped.dart': '',
      });

      final files = await filesOf(base, const [
        CodeTarget('flutter', codeRoot: 'flutter_ws'),
        CodeTarget('jaspr', codeRoot: 'jaspr_ws'),
      ]);

      expect(listed(files), [
        '${_at(base, 'proj/flutter_ws/').path}|lib/a.dart',
        '${_at(base, 'proj/jaspr_ws/').path}|web/b.dart',
      ]);
    });

    test('a file under the code root of a target nested in '
        'another belongs to the nested target only', () async {
      final base = await _base({
        'proj/.specstone/config.yaml':
            '${shippedPinsConfig()}targets:\n'
            '  outer:\n    code_root: ws\n'
            '  inner:\n    code_root: ws/inner\n',
        'proj/docs/specs/outer/TECH_STACK.md':
            '---\ncode:\n  - ./\n---\n# Tech stack\n',
        'proj/docs/specs/inner/TECH_STACK.md':
            '---\ncode:\n  - ./\n---\n# Tech stack\n',
        'proj/ws/a.dart': '',
        'proj/ws/inner/b.dart': '',
      });

      final files = await filesOf(base, const [
        CodeTarget('outer', codeRoot: 'ws'),
        CodeTarget('inner', codeRoot: 'ws/inner'),
      ]);

      expect(listed(files), [
        '${_at(base, 'proj/ws/').path}|a.dart',
        '${_at(base, 'proj/ws/inner/').path}|b.dart',
      ]);
    });

    test('with one unnamed target a shared tech stack entry is '
        'read from that root', () async {
      final base = await _base({
        'proj/.specstone/config.yaml': shippedPinsConfig(),
        'proj/docs/specs/TECH_STACK.md':
            '---\ncode:\n  - lib/\n---\n# Tech stack\n',
        'proj/app/lib/a.dart': '',
      });

      final files = await filesOf(base, const [
        CodeTarget(null, codeRoot: 'app'),
      ]);

      expect(listed(files), ['${_at(base, 'proj/app/').path}|lib/a.dart']);
    });
  });

  group('codeFilesOf with no code entry', () {
    test('a target whose docs list no code entry lists every file under its '
        'root, bar the docs and a nested root', () async {
      final base = await _base({
        'proj/.specstone/config.yaml':
            '${shippedPinsConfig()}targets:\n'
            '  outer:\n    code_root: .\n'
            '  inner:\n    code_root: inner\n',
        'proj/a.dart': '',
        'proj/lib/b.dart': '',
        'proj/inner/c.dart': '',
        'proj/docs/specs/outer/TECH_STACK.md':
            '---\ncode: []\n---\n# Tech stack\n',
      });
      final set = TemplateResolver().resolve(
        workingDirectory: _at(base, 'proj/'),
        homeDirectory: null,
      );

      final files = codeFilesOf(
        _at(base, 'proj/'),
        set,
        targets: const [
          CodeTarget('outer', codeRoot: '.'),
          CodeTarget('inner', codeRoot: 'inner'),
        ],
      );

      expect(
        [for (final f in files) '${f.root.path}|${f.path}'],
        [
          '${_at(base, 'proj/').path}|a.dart',
          '${_at(base, 'proj/').path}|lib/b.dart',
          '${_at(base, 'proj/inner/').path}|c.dart',
        ],
      );
    });
  });

  group('planAgentWrites', () {
    test('an empty root gets AGENT.md and AGENTS.md', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(_inputs(base), full: true);

      final expected = [_agentMd, 'AGENTS.md', ...skillPaths()];
      expect(_paths(plan), expected);
      expect(_writeAt(plan, _agentMd).text, agentMdText);
      expect(_writeAt(plan, _agentMd).isNew, isTrue);
      expect(_writeAt(plan, 'AGENTS.md').text, _inline());
      expect(_writeAt(plan, 'AGENTS.md').isAtTop, isFalse);
      expect(plan.topWrites, isEmpty);
      expect(plan.agentFileRoots, isEmpty);
      expect(plan.line, 'agent files: ${expected.length} files');
      expect(plan.paths, expected);
    });

    test('a plan with no write prints no line and lists no '
        'path', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.line, isEmpty);
      expect(plan.paths, isEmpty);
    });

    test('planAgentWrites adds each unoffered group after the listed '
        'ones', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(
        _inputs(base, groups: [AgentFolderGroup.shared]),
        full: false,
      );

      expect(plan.addedGroups, [
        'claude_code',
        'codex_agents',
        'cursor_agents',
      ]);
      expect(plan.agentFileGroups, [
        'shared',
        'claude_code',
        'codex_agents',
        'cursor_agents',
      ]);
      expect(plan.isEmpty, isFalse);
    });

    test(
      'a project with no GOAL.md or FEATURES.md still gets both lines in its '
      'import block, and check reports the missing docs',
      () async {
        final base = await _base({
          'proj/CLAUDE.md': 'Owner\n',
          'proj/docs/prds/PROJECT.md': '# Project\n',
        });

        final plan = planAgentWrites(_inputs(base), full: true);

        final text = _writeAt(plan, 'CLAUDE.md').text;
        expect(text, 'Owner\n\n${_imports('')}');
        expect(text, contains('docs/prds/GOAL.md'));
        expect(text, contains('docs/prds/FEATURES.md'));
        const featuresDoc = 'prds/FEATURES.md';
        final project = await writeCheckProject(
          without: {'docs/$goalDoc', 'docs/$featuresDoc'},
        );
        expect(
          spots(await checkOf(project), FindingKind.singularDocMissing),
          unorderedEquals([
            '$goalDoc:1: singular_doc_missing',
            '$featuresDoc:1: singular_doc_missing',
          ]),
        );
      },
    );

    test('a block is appended and the Owner text stays', () async {
      final base = await _base({'proj/CLAUDE.md': 'Owner text\n'});

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_writeAt(plan, 'CLAUDE.md').text, 'Owner text\n\n${_imports('')}');
      expect(_writeAt(plan, 'CLAUDE.md').isNew, isFalse);
      expect(_paths(plan), isNot(contains('AGENTS.md')));
    });

    test('a block with another body is replaced in place', () async {
      const old =
          '<!-- BEGIN specstone v0.0.1 -->\nold\n<!-- END specstone -->\n';
      final base = await _base({'proj/AGENTS.md': 'before\n${old}after\n'});

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(_writeAt(plan, 'AGENTS.md').text, 'before\n${_inline()}after\n');
    });

    test('a block that matches writes 0 bytes whatever its '
        'version', () async {
      final older = _inline().replaceFirst(specstoneVersion, '0.0.1');
      final base = await _base({
        'proj/AGENTS.md': older,
        'proj/.specstone/AGENT.md': agentMdText,
        for (final MapEntry(:key, :value) in _skillFiles().entries)
          'proj/$key': value,
      });

      for (final full in [true, false]) {
        final plan = planAgentWrites(_inputs(base), full: full);

        expect(plan.isEmpty, isTrue, reason: 'full: $full');
        expect(plan.line, isEmpty);
      }
    });

    test('files a pre-release CLI wrote plan no write for the '
        'next pre-release', () async {
      const first = '1.2.0-beta.1';
      const next = '1.2.0-beta.2';
      final base = await _base({
        'proj/CLAUDE.md': 'Owner\n',
        'proj/AGENTS.md': 'Owner\n',
        'proj/.github/copilot-instructions.md': 'Owner\n',
        'proj/.cursor/x.json': '{}',
      });
      _apply(
        base,
        planAgentWrites(_inputs(base, cliVersion: first), full: true),
      );
      final written = File.fromUri(_at(base, 'proj/').uri.resolve(_cursor))
          .readAsStringSync();

      expect(written, contains('<!-- BEGIN specstone v$first -->'));
      for (final full in [true, false]) {
        final plan = planAgentWrites(
          _inputs(base, cliVersion: next),
          full: full,
        );

        expect(_paths(plan), isEmpty, reason: 'full: $full');
        expect(plan.isEmpty, isTrue, reason: 'full: $full');
      }
    });

    test('a block body an older CLI wrote is replaced, the BEGIN '
        'line naming the pre-release', () async {
      const old =
          '<!-- BEGIN specstone v1.2.0-beta.1 -->\n'
          'old\n<!-- END specstone -->\n';
      final base = await _base({'proj/AGENTS.md': 'before\n${old}after\n'});

      final plan = planAgentWrites(
        _inputs(base, cliVersion: '1.2.0-beta.2'),
        full: false,
      );

      expect(
        _writeAt(plan, 'AGENTS.md').text,
        'before\n${inlineBlock(cliVersion: '1.2.0-beta.2')}after\n',
      );
    });

    test(
      'a .cursor rules file whose BEGIN line holds build '
      'metadata is never up to date; one naming another pre-release is',
      () async {
        const version = '1.2.0-beta.1';
        final rules = cursorRulesText(cliVersion: version);
        final withBuild = await _base({
          'proj/$_cursor': rules.replaceFirst('v$version', 'v1.2.0+build.5'),
          'proj/.specstone/AGENT.md': agentMdText,
        });
        final withOther = await _base({
          'proj/$_cursor': rules.replaceFirst('v$version', 'v1.2.0-beta.7'),
          'proj/.specstone/AGENT.md': agentMdText,
        });

        expect(
          () => planAgentWrites(
            _inputs(withBuild, cliVersion: version),
            full: false,
          ),
          throwsA(
            isA<MigrateFault>()
                .having(
                  (f) => f.code,
                  'code',
                  MigrateFaultCode.agentBlockMalformed,
                )
                .having((f) => f.file, 'file', _cursor),
          ),
        );
        expect(
          planAgentWrites(
            _inputs(withOther, cliVersion: version),
            full: false,
          ).isEmpty,
          isTrue,
        );
      },
    );

    test('AGENT.md with other bytes is rewritten', () async {
      final base = await _base({
        'proj/.specstone/AGENT.md': 'hand edit\n',
        'proj/AGENTS.md': _inline(),
      });

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(_paths(plan), [_agentMd]);
      expect(_writeAt(plan, _agentMd).isNew, isFalse);
    });

    test('a .cursor folder gets the rules file, not AGENTS.md', () async {
      final base = await _base({'proj/.cursor/x.json': '{}'});

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_paths(plan), [_agentMd, _cursor, ...skillPaths()]);
      expect(
        _writeAt(plan, _cursor).text,
        cursorRulesText(cliVersion: specstoneVersion),
      );
      expect(_writeAt(plan, _cursor).isNew, isTrue);
    });

    test('a .cursor folder holding only specstone- agents is no .cursor '
        'folder', () async {
      final base = await _base({
        'proj/.cursor/agents/specstone-x.md': 'x\n',
        'proj/.cursor/agents/specstone-y.md': 'y\n',
      });

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_paths(plan), contains('AGENTS.md'));
      expect(_paths(plan), isNot(contains(_cursor)));
    });

    test(
      'an agent without the specstone- prefix makes a .cursor folder',
      () async {
        final base = await _base({
          'proj/.cursor/agents/specstone-x.md': 'x\n',
          'proj/.cursor/agents/my-agent.md': 'mine\n',
        });

        final plan = planAgentWrites(_inputs(base), full: true);

        expect(_paths(plan), contains(_cursor));
        expect(_paths(plan), isNot(contains('AGENTS.md')));
      },
    );

    test('a .cursor file is no .cursor folder; AGENTS.md is made', () async {
      final base = await _base({'proj/.cursor': 'not a folder'});

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_paths(plan), [
        _agentMd,
        'AGENTS.md',
        for (final path in skillPaths())
          if (!path.startsWith('.cursor/')) path,
      ]);
      expect(plan.skipped, ['.cursor is not a folder; left as it is']);
    });

    test('a group whose folder is a file or an outside link is skipped and '
        'never added to the list, the others are', () async {
      final base = await _base({
        'proj/.cursor': 'not a folder',
        'outside/skills/keep.txt': 'x',
      });
      Link(_at(base, 'proj/.agents').path)
          .createSync(_at(base, 'outside').path);

      final plan = planAgentWrites(
        _inputs(base, groups: const []),
        full: false,
      );

      expect(plan.addedGroups, ['claude_code', 'codex_agents']);
      expect(plan.agentFileGroups, ['claude_code', 'codex_agents']);
      expect(
        plan.skipped,
        containsAll([
          '.cursor is not a folder; left as it is',
          '.agents reaches outside the project root; left as it is',
        ]),
      );
    });

    test('a .cursor rules file differing in frontmatter only is '
        'rewritten whole', () async {
      final base = await _base({
        'proj/$_cursor': cursorRulesText(cliVersion: specstoneVersion)
            .replaceFirst('alwaysApply: true', 'alwaysApply: false'),
        'proj/.specstone/AGENT.md': agentMdText,
      });

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(
        _writeAt(plan, _cursor).text,
        cursorRulesText(cliVersion: specstoneVersion),
      );
    });

    test('CRLF and a byte order mark stay', () async {
      const crlf = 'Owner\r\ntext\r\n';
      final base = await _base({'proj/CLAUDE.md': '﻿$crlf'});

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(
        _writeAt(plan, 'CLAUDE.md').text,
        '﻿$crlf\r\n${_imports('').replaceAll('\n', '\r\n')}',
      );
    });

    test('a marker inside the Owner fence is no marker', () async {
      const fenced = '```\n<!-- BEGIN specstone v1.0.0 -->\n```\n';
      final base = await _base({'proj/CLAUDE.md': fenced});

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_writeAt(plan, 'CLAUDE.md').text, '$fenced\n${_imports('')}');
    });

    test('a malformed file refuses the plan, naming every '
        'malformed file with its first marker line', () async {
      final base = await _base({
        'proj/CLAUDE.md': 'x\n<!-- BEGIN specstone v1.0.0 -->\nbody\n',
        'proj/AGENTS.md': '<!-- END specstone -->\n',
        'proj/GEMINI.md': 'fine\n',
      });

      for (final full in [true, false]) {
        expect(
          () => planAgentWrites(_inputs(base), full: full),
          throwsA(
            isA<MigrateFault>()
                .having(
                  (f) => f.code,
                  'code',
                  MigrateFaultCode.agentBlockMalformed,
                )
                .having((f) => f.file, 'file', 'CLAUDE.md')
                .having((f) => f.line, 'line', 2)
                .having((f) => f.more.single.file, 'second file', 'AGENTS.md')
                .having((f) => f.more.single.line, 'second line', 1)
                .having((f) => f.exitStatus, 'exit', 65),
          ),
        );
      }
    });

    test('an unclosed fence names closing it as its own fix', () async {
      final base = await _base({
        'proj/CLAUDE.md': 'x\n```\ncode\n',
        'proj/AGENTS.md': '<!-- BEGIN specstone v1.0.0 -->\nbody\n',
      });

      expect(
        () => planAgentWrites(_inputs(base), full: true),
        throwsA(
          isA<MigrateFault>()
              .having((f) => f.file, 'file', 'CLAUDE.md')
              .having((f) => f.line, 'line', 2)
              .having(
                (f) => f.message,
                'message',
                'close the code fence that opens on this line, then run the '
                    'command again',
              )
              .having(
                (f) => f.more.single.message,
                'second message',
                isNot(contains('close the code fence')),
              ),
        ),
      );
    });

    test('one file with an open fence and malformed marker lines names the '
        'fence alone as the fix', () async {
      final base = await _base({
        'proj/CLAUDE.md':
            'x\n<!-- BEGIN specstone v1.0.0 -->\nbody\n```\ncode\n',
      });

      for (final full in [true, false]) {
        expect(
          () => planAgentWrites(_inputs(base), full: full),
          throwsA(
            isA<MigrateFault>()
                .having(
                  (f) => f.code,
                  'code',
                  MigrateFaultCode.agentBlockMalformed,
                )
                .having((f) => f.file, 'file', 'CLAUDE.md')
                .having((f) => f.line, 'line', 4)
                .having(
                  (f) => f.message,
                  'message',
                  'close the code fence that opens on this line, then run the '
                      'command again',
                )
                .having((f) => f.more, 'more', isEmpty)
                .having((f) => f.exitStatus, 'exit', 65),
          ),
        );
      }
    });

    test('an unclosed fence after a well-formed block still wins '
        'the line', () async {
      final base = await _base({
        'proj/CLAUDE.md': '${_imports('')}x\n```\ncode\n',
      });

      expect(
        () => planAgentWrites(_inputs(base), full: true),
        throwsA(
          isA<MigrateFault>()
              .having((f) => f.file, 'file', 'CLAUDE.md')
              .having((f) => f.line, 'line', 8)
              .having(
                (f) => f.message,
                'message',
                'close the code fence that opens on this line, then run the '
                    'command again',
              ),
        ),
      );
    });

    test('a malformed file at a listed top refuses too', () async {
      final base = await _base({
        'other/.git/HEAD': 'ref\n',
        'other/AGENTS.md': '<!-- END specstone -->\n',
      });

      expect(
        () => planAgentWrites(
          _inputs(base, code: ['other/'], roots: ['../other']),
          full: false,
        ),
        throwsA(
          isA<MigrateFault>().having(
            (f) => f.file,
            'file',
            '../other/AGENTS.md',
          ),
        ),
      );
    });

    test('an unlisted top in another repository is written and '
        'listed once; its imports run to the project root', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/CLAUDE.md': 'Owner\n',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/', 'proj/other/']),
        full: true,
      );

      expect(_paths(plan), [
        _agentMd,
        'AGENTS.md',
        ...skillPaths(),
        'other/CLAUDE.md',
        ...skillPaths('other/'),
      ]);
      final write = _writeAt(plan, 'other/CLAUDE.md');
      expect(write.text, 'Owner\n\n${_imports('../')}');
      expect(write.isAtTop, isTrue);
      expect(plan.agentFileRoots, ['other']);
    });

    test('the goal import path runs from the file folder', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/CLAUDE.md': 'Owner\n',
        'proj/CLAUDE.md': 'Owner\n',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/']),
        full: true,
      );

      expect(
        _writeAt(plan, 'CLAUDE.md').text,
        contains(
          '@docs/prds/PROJECT.md\n@docs/prds/GOAL.md\n@docs/prds/FEATURES.md\n',
        ),
      );
      expect(
        _writeAt(plan, 'other/CLAUDE.md').text,
        contains(
          '@../docs/prds/PROJECT.md\n@../docs/prds/GOAL.md\n@../docs/prds/FEATURES.md\n',
        ),
      );
    });

    test('a top reached by two code roots and by a link is '
        'written once', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/lib/a': '',
      });
      Link(_at(base, 'viaLink').path)
          .createSync(_at(base, 'proj/other/lib').path);

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/lib/', 'viaLink/', 'proj/other/']),
        full: true,
      );

      expect(plan.topWrites.map((w) => w.path), [
        'other/AGENTS.md',
        ...skillPaths('other/'),
      ]);
      expect(plan.agentFileRoots, ['other']);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a missing code folder under a link to another '
        'repository finds that repository top', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/.keep': '',
      });
      Link(_at(base, 'viaLink').path).createSync(_at(base, 'proj/other').path);

      expect(
        repositoryTopOf(_at(base, 'viaLink/not/there'))?.path,
        _at(base, 'proj/other').path,
      );
      final plan = planAgentWrites(
        _inputs(base, code: ['viaLink/not/there/']),
        full: true,
      );

      expect(plan.agentFileRoots, ['other']);
      expect(plan.topWrites.map((w) => w.path), [
        'other/AGENTS.md',
        ...skillPaths('other/'),
      ]);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a listed top that no code root reaches is neither refreshed '
        'nor checked, and stays listed', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/AGENTS.md': 'x\n<!-- END specstone -->\n',
        'proj/.specstone/AGENT.md': agentMdText,
        'proj/AGENTS.md': _inline(),
      });
      final inputs = _inputs(base, roots: ['other']);

      final plan = planAgentWrites(inputs, full: false);

      expect(plan.isEmpty, isTrue);
      expect(plan.agentFileRoots, ['other']);
      expect(agentFileDrifts(inputs), isEmpty);
    });

    test('a repository nested in the project is a top, written at the '
        'top and listed', () async {
      final base = await _base({
        'proj/vendor/.git/HEAD': 'ref\n',
        'proj/vendor/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/vendor/lib/']),
        full: true,
      );

      expect(plan.topWrites.map((w) => w.path), [
        'vendor/AGENTS.md',
        ...skillPaths('vendor/'),
      ]);
      expect(plan.topWrites.every((write) => write.isAtTop), isTrue);
      expect(plan.agentFileRoots, ['vendor']);
    });

    test('an instruction file that is not UTF-8 is skipped, with no '
        'write and no drift', () async {
      final base = await _base({
        'proj/.specstone/AGENT.md': agentMdText,
        for (final MapEntry(:key, :value) in _skillFiles().entries)
          'proj/$key': value,
      });
      File.fromUri(_at(base, 'proj/').uri.resolve('CLAUDE.md'))
          .writeAsBytesSync([0xFF, 0xFE, 0x41, 0x80]);
      final inputs = _inputs(base);

      expect(planAgentWrites(inputs, full: true).isEmpty, isTrue);
      expect(agentFileDrifts(inputs), isEmpty);
    });

    test('a .git file at the top qualifies it', () async {
      final base = await _base({
        'proj/other/.git': _gitFile,
        'proj/other/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/lib/']),
        full: true,
      );

      expect(plan.agentFileRoots, ['other']);
    });

    test('a code root inside no repository takes no files', () async {
      final base = await _base({'free/lib/a': ''});

      final plan = planAgentWrites(
        _inputs(base, code: ['free/lib/']),
        full: true,
      );

      expect(plan.topWrites, isEmpty);
      expect(plan.agentFileRoots, isEmpty);
    });

    test('a code root in the repository that holds the project '
        'root takes no files', () async {
      final base = await _base({
        '.git/HEAD': 'ref\n',
        'lib/a.dart': '',
        'proj/.keep': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['lib/', 'proj/']),
        full: true,
      );

      expect(plan.topWrites, isEmpty);
      expect(plan.agentFileRoots, isEmpty);
    });

    test('a listed top is refreshed, never created into', () async {
      const stale =
          '<!-- BEGIN specstone v0.0.1 -->\nold\n<!-- END specstone -->\n';
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/AGENTS.md': stale,
        'proj/.keep': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/'], roots: ['other']),
        full: false,
      );

      expect(plan.rootWrites, isEmpty);
      expect(plan.topWrites.single.path, 'other/AGENTS.md');
      expect(plan.agentFileRoots, ['other']);
    });

    test('a listed top whose files the Owner deleted stays '
        'empty', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/.keep': '',
      });

      for (final full in [true, false]) {
        final plan = planAgentWrites(
          _inputs(base, code: ['proj/other/'], roots: ['other']),
          full: full,
        );

        expect(plan.topWrites, isEmpty, reason: 'full: $full');
      }
    });

    test('an unlisted top whose files already match is listed '
        'with 0 bytes written', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/AGENTS.md': _inline(),
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
        for (final MapEntry(:key, :value) in _skillFiles().entries)
          'proj/other/$key': value,
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/']),
        full: false,
      );

      expect(plan.topWrites, isEmpty);
      expect(plan.agentFileRoots, ['other']);
      expect(plan.isEmpty, isFalse);
      expect(plan.line, isEmpty);
    });

    test('a non-full plan at the root creates nothing', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.isEmpty, isTrue);
    });

    test('AGENT.md returns only while a block imports it', () async {
      final importing = await _base({'proj/CLAUDE.md': _imports('')});
      final inlineOnly = await _base({'proj/AGENTS.md': _inline()});

      expect(_paths(planAgentWrites(_inputs(importing), full: false)), [
        _agentMd,
      ]);
      expect(planAgentWrites(_inputs(inlineOnly), full: false).isEmpty, isTrue);
    });

    test('the unlisted-top trigger brings AGENT.md back for an '
        'import block it writes', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/GEMINI.md': 'Owner\n',
        'proj/.keep': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/']),
        full: false,
      );

      expect(_paths(plan), [
        _agentMd,
        'other/GEMINI.md',
        ...skillPaths('other/'),
      ]);
    });

    test('two names for one file give one inline write', () async {
      final base = await _base({'proj/CLAUDE.md': 'Owner\n'});
      Link(_at(base, 'proj/').uri.resolve('AGENTS.md').toFilePath())
          .createSync('CLAUDE.md');

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_paths(plan), [_agentMd, 'CLAUDE.md', ...skillPaths()]);
      expect(_writeAt(plan, 'CLAUDE.md').text, 'Owner\n\n${_inline()}');
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a symbolic-link instruction file plans a write from '
        'its target and keeps its own path', () async {
      final base = await _base({
        'proj/shared/CLAUDE.md': 'Shared\n',
        'proj/.keep': '',
      });
      Link(_at(base, 'proj/').uri.resolve('CLAUDE.md').toFilePath()).createSync(
        _at(base, 'proj/shared/CLAUDE.md').path.replaceAll(RegExp(r'/$'), ''),
      );

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_writeAt(plan, 'CLAUDE.md').text, 'Shared\n\n${_imports('')}');
      expect(_paths(plan), isNot(contains('AGENTS.md')));
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a folder above the instruction file linked to a folder inside the '
        'project is written through, joins the write set by its real path, '
        'and stays a link', () async {
      final base = await _base({
        'proj/shared/gh/copilot-instructions.md': 'Shared\n',
        'proj/.keep': '',
      });
      final folder = _at(base, 'proj/').uri.resolve('.github').toFilePath();
      Link(folder).createSync('shared/gh');

      final plan = planAgentWrites(_inputs(base), full: true);

      final write = _writeAt(plan, '.github/copilot-instructions.md');
      expect(write.text, 'Shared\n\n${_inline()}');
      expect(
        plan.writeSet,
        contains(_real(base, 'shared/gh/copilot-instructions.md')),
      );
      expect(plan.skipped, isEmpty);

      _apply(base, plan);

      expect(FileSystemEntity.isLinkSync(folder), isTrue);
      expect(
        File(_real(base, 'shared/gh/copilot-instructions.md'))
            .readAsStringSync(),
        'Shared\n\n${_inline()}',
      );
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a folder above the instruction file linked to a folder outside the '
        'project is named and left', () async {
      final base = await _base({
        'shared/gh/copilot-instructions.md': 'Shared\n',
        'proj/.keep': '',
      });
      Link(_at(base, 'proj/').uri.resolve('.github').toFilePath())
          .createSync('../shared/gh');

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(_paths(plan), isNot(contains('.github/copilot-instructions.md')));
      const line =
          '.github/copilot-instructions.md reaches outside the project root; '
          'left as it is';
      expect(plan.skipped, [line]);
      expect(
        plan.writeSet,
        isNot(contains(_real(base, '../shared/gh/copilot-instructions.md'))),
      );
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('an agent file the run would write or create, whose path the disk '
        'cannot resolve, is named on stderr and left', () async {
      final base = await _base({'proj/.specstone/keep': ''});
      final root = _at(base, 'proj/').uri;
      Link(root.resolve('AGENTS.md').toFilePath()).createSync('loop');
      Link(root.resolve('loop').toFilePath()).createSync('AGENTS.md');
      Link(root.resolve(_agentMd).toFilePath()).createSync('agent-loop');
      Link(root.resolve('.specstone/agent-loop').toFilePath())
          .createSync('AGENT.md');
      final inputs = _inputs(base);

      final plan = planAgentWrites(inputs, full: true);

      expect(plan.skipped, [
        '.specstone/AGENT.md cannot be resolved; left as it is',
        'AGENTS.md cannot be resolved; left as it is',
      ]);
      expect(_paths(plan), skillPaths());
      expect(plan.writeSet, {
        for (final path in skillPaths()) _real(base, path),
      });
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a file left outside the project root that the run would leave '
        'unchanged is not named on stderr', () async {
      final base = await _base({
        'shared/CLAUDE.md': _imports(''),
        'shared/AGENT.md': agentMdText,
        ..._skillFiles('proj/'),
        'proj/.specstone/keep': '',
      });
      final root = _at(base, 'proj/').uri;
      Link(root.resolve('CLAUDE.md').toFilePath())
          .createSync(_at(base, 'shared/CLAUDE.md').path);
      Link(root.resolve(_agentMd).toFilePath())
          .createSync(_at(base, 'shared/AGENT.md').path);
      final inputs = _inputs(base);

      final plan = planAgentWrites(inputs, full: true);

      expect(plan.skipped, isEmpty);
      expect(plan.isEmpty, isTrue);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a file whose path the disk cannot resolve that the run would '
        'leave unchanged is not named on stderr', () async {
      final base = await _base({
        ..._skillFiles('proj/'),
        'proj/.specstone/keep': '',
      });
      final root = _at(base, 'proj/').uri;
      Link(root.resolve('AGENTS.md').toFilePath()).createSync('loop');
      Link(root.resolve('loop').toFilePath()).createSync('AGENTS.md');
      Link(root.resolve(_agentMd).toFilePath()).createSync('agent-loop');
      Link(root.resolve('.specstone/agent-loop').toFilePath())
          .createSync('AGENT.md');

      final plan = planAgentWrites(_inputs(base), full: false);

      expect(plan.skipped, isEmpty);
      expect(plan.isEmpty, isTrue);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('a top in another repository, outside the project '
        'root, is named and left: no write, not listed', () async {
      final base = await _base({
        'other/.git/HEAD': 'ref\n',
        'other/CLAUDE.md': 'Owner\n',
        'proj/.keep': '',
      });
      final inputs = _inputs(base, code: ['other/']);

      final plan = planAgentWrites(inputs, full: true);

      expect(_paths(plan), [_agentMd, 'AGENTS.md', ...skillPaths()]);
      expect(plan.skipped, [
        '../other/CLAUDE.md reaches outside the project root; left as it is',
        '../other reaches outside the project root; left as it is',
      ]);
      expect(plan.agentFileRoots, isEmpty);
      expect(plan.addedRoots, isEmpty);
      expect(plan.writeSet, isNot(contains(contains('other'))));
      expect(agentFileDrifts(inputs), isEmpty);
    });

    test('a root file linked to a file outside the project root '
        'is named and left, and the plan lists no write for it', () async {
      final base = await _base({
        'shared/CLAUDE.md': 'Shared\n',
        'proj/.keep': '',
      });
      Link(_at(base, 'proj/').uri.resolve('CLAUDE.md').toFilePath()).createSync(
        _at(base, 'shared/CLAUDE.md').path.replaceAll(RegExp(r'/$'), ''),
      );
      final inputs = _inputs(base);

      final plan = planAgentWrites(inputs, full: true);

      expect(_paths(plan), [_agentMd, ...skillPaths()]);
      expect(plan.skipped, [
        'CLAUDE.md reaches outside the project root; left as it is',
      ]);
      expect(plan.writeSet, {
        for (final path in [_agentMd, ...skillPaths()]) _real(base, path),
      });
      expect(agentFileDrifts(inputs), isEmpty);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('an instruction file linked into .git and an AGENT.md '
        'linked outside the project are named by their own reasons', () async {
      final base = await _base({
        'victim.txt': 'mine\n',
        'proj/.git/config': '[core]\n',
        'proj/.specstone/keep': '',
      });
      Link(_at(base, 'proj/').uri.resolve('CLAUDE.md').toFilePath())
          .createSync('.git/config');
      Link(_at(base, 'proj/').uri.resolve(_agentMd).toFilePath())
          .createSync('../../victim.txt');
      final inputs = _inputs(base);

      final plan = planAgentWrites(inputs, full: true);

      expect(plan.skipped, [
        '.specstone/AGENT.md reaches outside the project root; left as it is',
        'CLAUDE.md lies under .git; left as it is',
      ]);
      expect(_paths(plan), skillPaths());
      expect(plan.writeSet, {
        for (final path in skillPaths()) _real(base, path),
      });
      expect(agentFileDrifts(inputs), isEmpty);
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    group('a root file linked to a file at a top', () {
      const stale =
          'Owner\n<!-- BEGIN specstone v0.0.1 -->\nold rules\n'
          '<!-- END specstone -->\n';

      Future<Directory> linkedBase(String topText) async {
        final base = await _base({
          'proj/other/.git/HEAD': 'ref\n',
          'proj/other/AGENTS.md': topText,
          'proj/.keep': '',
        });
        Link(_at(base, 'proj/').uri.resolve('AGENTS.md').toFilePath())
            .createSync('other/AGENTS.md');
        return base;
      }

      test('gives one write, the root one, and one drift', () async {
        final base = await linkedBase(stale);
        final inputs = _inputs(base, code: ['proj/other/'], roots: ['other']);

        final plan = planAgentWrites(inputs, full: false);

        expect(_paths(plan), ['AGENTS.md']);
        expect(_writeAt(plan, 'AGENTS.md').text, 'Owner\n${_inline()}');
        expect(agentFileDrifts(inputs), [
          const AgentDrift(
            path: 'AGENTS.md',
            line: 2,
            kind: AgentDriftKind.blockStale,
          ),
        ]);
      });

      test('takes the full upsert of the unlisted top', () async {
        final base = await linkedBase('Owner\n');

        final plan = planAgentWrites(
          _inputs(base, code: ['proj/other/']),
          full: false,
        );

        expect(_paths(plan), ['AGENTS.md', ...skillPaths('other/')]);
        expect(_writeAt(plan, 'AGENTS.md').text, 'Owner\n\n${_inline()}');
        expect(plan.addedRoots, ['other']);
      });
    }, skip: Platform.isWindows ? 'symbolic links need a privilege' : null);

    test('writing twice changes 0 bytes the second time', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/CLAUDE.md': 'Owner\n',
        'proj/GEMINI.md': 'Mine\n',
        'proj/.cursor/x': '',
      });
      final first = planAgentWrites(
        _inputs(base, code: ['proj/other/']),
        full: true,
      );
      _apply(base, first);

      final second = planAgentWrites(
        _inputs(base, code: ['proj/other/'], roots: first.agentFileRoots),
        full: true,
      );

      expect(second.isEmpty, isTrue);
    });
  });

  group('agentFileDrifts', () {
    Future<Directory> fresh([Map<String, String> extra = const {}]) async {
      final base = await _base({'proj/CLAUDE.md': 'Owner\n', ...extra});
      _apply(base, planAgentWrites(_inputs(base), full: true));
      return base;
    }

    test('every file as the CLI writes it has no drift', () async {
      final base = await fresh({'proj/.cursor/x': ''});
      _apply(base, planAgentWrites(_inputs(base), full: true));

      expect(agentFileDrifts(_inputs(base)), isEmpty);
    });

    test('an older version in the BEGIN line is no drift', () async {
      final base = await _base({
        'proj/AGENTS.md': _inline().replaceFirst(specstoneVersion, '0.0.1'),
        'proj/.specstone/AGENT.md': agentMdText,
      });

      expect(agentFileDrifts(_inputs(base)), isEmpty);
    });

    test('a hand-edited rule line is one blockStale on the '
        'BEGIN line', () async {
      final base = await _base({
        'proj/AGENTS.md': 'top\n${_inline().replaceFirst('Rules', 'Rule')}',
        'proj/.specstone/AGENT.md': agentMdText,
      });

      expect(agentFileDrifts(_inputs(base)), [
        const AgentDrift(
          path: 'AGENTS.md',
          line: 2,
          kind: AgentDriftKind.blockStale,
        ),
      ]);
    });

    test('no block, and no rules file, is no drift', () async {
      final base = await _base({
        'proj/CLAUDE.md': 'Owner only\n',
        'proj/.cursor/x': '',
      });

      expect(agentFileDrifts(_inputs(base)), isEmpty);
    });

    test('an import block with AGENT.md missing is one '
        'agentMdMissing on its BEGIN line', () async {
      final base = await _base({'proj/CLAUDE.md': 'x\n${_imports('')}'});

      expect(agentFileDrifts(_inputs(base)), [
        const AgentDrift(
          path: 'CLAUDE.md',
          line: 2,
          kind: AgentDriftKind.agentMdMissing,
        ),
      ]);
    });

    test('AGENT.md with other bytes is one agentMdStale on '
        'line 1', () async {
      final base = await _base({
        'proj/.specstone/AGENT.md': 'edited\n',
        'proj/AGENTS.md': _inline(),
      });

      expect(agentFileDrifts(_inputs(base)), [
        const AgentDrift(
          path: _agentMd,
          line: 1,
          kind: AgentDriftKind.agentMdStale,
        ),
      ]);
    });

    test('a malformed file is one markersMalformed on its first '
        'marker line', () async {
      final base = await _base({
        'proj/AGENTS.md': 'x\n<!-- END specstone -->\n',
      });

      expect(agentFileDrifts(_inputs(base)), [
        const AgentDrift(
          path: 'AGENTS.md',
          line: 2,
          kind: AgentDriftKind.markersMalformed,
        ),
      ]);
    });

    test('a project without blocks or AGENT.md has no drift', () async {
      final base = await _base({'proj/.keep': ''});

      expect(agentFileDrifts(_inputs(base)), isEmpty);
    });

    test('CRLF with a matching block is no drift', () async {
      final base = await _base({
        'proj/AGENTS.md': _inline().replaceAll('\n', '\r\n'),
        'proj/.specstone/AGENT.md': agentMdText,
      });

      expect(agentFileDrifts(_inputs(base)), isEmpty);
    });

    test('a rules file differing in frontmatter is on line '
        '1; one differing in body is on its BEGIN line', () async {
      final text = cursorRulesText(cliVersion: specstoneVersion);
      final frontmatter = await _base({
        'proj/$_cursor': text.replaceFirst('true', 'false'),
        'proj/.specstone/AGENT.md': agentMdText,
      });
      final both = await _base({
        'proj/$_cursor': text
            .replaceFirst('true', 'false')
            .replaceFirst('Rules', 'Rule'),
        'proj/.specstone/AGENT.md': agentMdText,
      });

      expect(agentFileDrifts(_inputs(frontmatter)), [
        const AgentDrift(
          path: _cursor,
          line: 1,
          kind: AgentDriftKind.blockStale,
        ),
      ]);
      expect(agentFileDrifts(_inputs(both)), [
        const AgentDrift(
          path: _cursor,
          line: 4,
          kind: AgentDriftKind.blockStale,
        ),
      ]);
    });

    test('a stale block at a listed top names that path', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/AGENTS.md': _inline().replaceFirst('Rules', 'Rule'),
        'proj/.keep': '',
      });

      expect(
        agentFileDrifts(_inputs(base, code: ['proj/other/'], roots: ['other'])),
        [
          const AgentDrift(
            path: 'other/AGENTS.md',
            line: 1,
            kind: AgentDriftKind.blockStale,
          ),
        ],
      );
    });

    test('an unlisted top is one topUnlisted on line 1, whatever '
        'its files hold', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/AGENTS.md': _inline().replaceFirst('Rules', 'Rule'),
        'proj/.keep': '',
      });

      expect(
        agentFileDrifts(_inputs(base, code: ['proj/other/', 'proj/other/'])),
        [
          const AgentDrift(
            path: 'other',
            line: 1,
            kind: AgentDriftKind.topUnlisted,
          ),
        ],
      );
    });

    test('a listed top whose files were deleted is no drift', () async {
      final base = await _base({
        'proj/other/.git/HEAD': 'ref\n',
        'proj/.keep': '',
      });

      expect(
        agentFileDrifts(_inputs(base, code: ['proj/other/'], roots: ['other'])),
        isEmpty,
      );
    });

    test('a code root in no repository, or in the project '
        'repository, raises nothing', () async {
      final base = await _base({
        'free/lib/a': '',
        'proj/lib/a': '',
        'proj/.git/HEAD': 'ref\n',
      });

      expect(
        agentFileDrifts(_inputs(base, code: ['free/lib/', 'proj/lib/'])),
        isEmpty,
      );
    });
  });

  group('one predicate', () {
    final fixtures = <String, Map<String, String>>{
      'empty root': {'proj/.keep': ''},
      'owner file only': {'proj/CLAUDE.md': 'Owner\n'},
      'current inline': {
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
      },
      'stale inline': {
        'proj/AGENTS.md':
            '<!-- BEGIN specstone v1.0.0 -->\nold\n'
            '<!-- END specstone -->\n',
        'proj/.specstone/AGENT.md': agentMdText,
      },
      'import without AGENT.md': {'proj/CLAUDE.md': _imports('')},
      'AGENT.md edited': {'proj/.specstone/AGENT.md': 'x\n'},
      'AGENT.md alone': {'proj/.specstone/AGENT.md': agentMdText},
      'cursor folder': {'proj/.cursor/x': ''},
      'cursor stale': {
        'proj/$_cursor': 'plain\n',
        'proj/.specstone/AGENT.md': agentMdText,
      },
      'crlf current': {
        'proj/GEMINI.md': _imports('').replaceAll('\n', '\r\n'),
        'proj/.specstone/AGENT.md': agentMdText,
      },
    };

    for (final MapEntry(:key, :value) in fixtures.entries) {
      test('drifts are empty exactly when the non-full plan is '
          'empty ($key)', () async {
        final base = await _base(value);

        expect(
          agentFileDrifts(_inputs(base)).isEmpty,
          planAgentWrites(_inputs(base), full: false).isEmpty,
        );
      });
    }

    test('the same holds with unlisted, listed, and clean tops', () async {
      final shared = {
        'proj/.specstone/AGENT.md': agentMdText,
        'proj/AGENTS.md': _inline(),
        'proj/other/.git/HEAD': 'ref\n',
      };
      final cases = <(Map<String, String>, List<String>)>[
        ({...shared}, []),
        ({...shared, 'proj/other/AGENTS.md': _inline()}, []),
        ({...shared, 'proj/other/AGENTS.md': _inline()}, ['other']),
        ({...shared, 'proj/other/AGENTS.md': 'x\n'}, ['other']),
        ({...shared, 'proj/other/CLAUDE.md': _imports('../')}, ['other']),
      ];
      for (final (files, roots) in cases) {
        final base = await _base(files);
        final inputs = _inputs(base, code: ['proj/other/'], roots: roots);

        expect(
          agentFileDrifts(inputs).isEmpty,
          planAgentWrites(inputs, full: false).isEmpty,
          reason: '$files $roots',
        );
      }
    });
  });

  group('planAgentWrites with the Claude Code settings file', () {
    const staleSettings =
        '{\n'
        '  "permissions": {"allow": ["Bash(ls)"]},\n'
        '  "hooks": {\n'
        '    "PostToolUse": [\n'
        '      {\n'
        '        "matcher": "Write",\n'
        '        "hooks": [\n'
        '          {"type": "command", "command": "specstone", '
        '"args": ["hook", "post-edit"]}\n'
        '        ]\n'
        '      }\n'
        '    ]\n'
        '  }\n'
        '}\n';

    /// Every skill, agent, and settings file as a run writes it, but for those
    /// of [skip].
    Map<String, String> filesBut(Set<String> skip, [String prefix = 'proj/']) =>
        {
          for (final MapEntry(:key, :value) in skillFileTexts().entries)
            if (!skip.contains(key)) '$prefix$key': value,
        };

    test('a full run creates the file at the root beside the skills', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(_inputs(base), full: true);

      final write = _writeAt(plan, settingsFilePath);
      expect(write.text, settingsFileText);
      expect(write.isNew, isTrue);
      expect(write.before, isNull);
      expect(write.isAtTop, isFalse);
      expect(plan.rootWrites, contains(write));
      expect(plan.writeSet, contains(_real(base, settingsFilePath)));
      expect(plan.line, 'agent files: ${2 + skillFileCount} files');
    });

    test(
      'a full run merges into a stale file and keeps the Owner keys',
      () async {
        final base = await _base({
          ...filesBut({settingsFilePath}),
          'proj/$settingsFilePath': staleSettings,
        });

        final plan = planAgentWrites(_inputs(base), full: true);

        final write = _writeAt(plan, settingsFilePath);
        expect(write.isNew, isFalse);
        expect(write.before, isNotNull);
        expect(write.text, contains('"permissions"'));
        expect(write.text, contains('"Bash(ls)"'));
        expect(write.text, isNot(contains('"matcher": "Write",')));
        expect(plan.trash, isEmpty);
      },
    );

    test('a group in use plans the file only when it is not current', () async {
      final current = await _base({
        ...filesBut({}),
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
      });
      final missing = await _base({
        ...filesBut({settingsFilePath}),
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
      });
      final stale = await _base({
        ...filesBut({settingsFilePath}),
        'proj/$settingsFilePath': staleSettings,
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
      });

      expect(planAgentWrites(_inputs(current), full: false).paths, isEmpty);
      expect(planAgentWrites(_inputs(missing), full: false).paths, [
        settingsFilePath,
      ]);
      expect(planAgentWrites(_inputs(stale), full: false).paths, [
        settingsFilePath,
      ]);
    });

    test('an opted-out group neither reads nor plans the file', () async {
      final base = await _base({
        ...filesBut({
          for (final path in skillPaths())
            if (path.startsWith('.claude/')) path,
        }),
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
        'proj/$settingsFilePath': staleSettings,
      });
      final inputs = PlanInputs(_at(base, 'proj/'));

      final plan = inputs.collect(
        () => planAgentWrites(_inputs(base), full: false),
      );

      expect(plan.paths, isEmpty);
      expect(inputs.lines, isNot(contains(settingsFilePath)));
      expect(
        File(_real(base, settingsFilePath)).readAsStringSync(),
        staleSettings,
      );
    });

    test('a file at a repository top is a top write', () async {
      final base = await _base({
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
        ...filesBut({}),
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/lib/']),
        full: false,
      );

      final write = _writeAt(plan, 'other/$settingsFilePath');
      expect(write.isAtTop, isTrue);
      expect(
        plan.rootWrites.map((write) => write.path),
        isNot(contains(write.path)),
      );
      expect(plan.topWrites, contains(write));
    });

    test('a malformed file refuses naming it, dry run or not, and writes '
        'nothing', () async {
      for (final text in [
        '{"hooks": ',
        '[]\n',
        '{"hooks": []}\n',
        '{"hooks": {"PostToolUse": {}}}\n',
        '// c\n{}\n',
      ]) {
        final base = await _base({'proj/$settingsFilePath': text});

        for (final full in [true, false]) {
          final inputs = _inputs(base);
          // `full: false` takes part through a specstone entry.
          if (!full) {
            File(_real(base, '.claude/skills/specstone-x/SKILL.md'))
              ..parent.createSync(recursive: true)
              ..writeAsStringSync('x');
          }

          expect(
            () => planAgentWrites(inputs, full: full),
            throwsA(
              isA<MigrateFault>()
                  .having(
                    (f) => f.code,
                    'code',
                    MigrateFaultCode.agentBlockMalformed,
                  )
                  .having((f) => f.file, 'file', settingsFilePath),
            ),
            reason: '$text full: $full',
          );
        }
        expect(File(_real(base, settingsFilePath)).readAsStringSync(), text);
      }
    });

    test('a malformed file refuses with the parse failure and the hand-repair '
        'wording, so the Owner knows what to repair', () async {
      const repair =
          '; repair the file by hand so it is one JSON object, then run the '
          'command again';
      final cases = <(List<int>, Object)>[
        (utf8.encode('{"hooks": '), matches(RegExp(r'^[^;"]+ at offset \d+$'))),
        (utf8.encode('// c\n{}\n'), matches(RegExp(r'^[^;"]+ at offset \d+$'))),
        (utf8.encode('[]\n'), 'the top level is not a JSON object'),
        (utf8.encode('{"hooks": []}\n'), '"hooks" is not a JSON object'),
        (
          utf8.encode('{"hooks": {"PostToolUse": {}}}\n'),
          '"hooks.PostToolUse" is not an array',
        ),
        (const [0xff, 0xfe, 0x7b], 'the file is not valid UTF-8'),
      ];

      for (final (bytes, failure) in cases) {
        final base = await _base({'proj/.keep': ''});
        File(_real(base, settingsFilePath))
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(bytes);

        for (final full in [true, false]) {
          final inputs = _inputs(base);
          // `full: false` takes part through a specstone entry.
          if (!full) {
            File(_real(base, '.claude/skills/specstone-x/SKILL.md'))
              ..parent.createSync(recursive: true)
              ..writeAsStringSync('x');
          }

          expect(
            () => planAgentWrites(inputs, full: full),
            throwsA(
              isA<MigrateFault>()
                  .having((f) => f.file, 'file', settingsFilePath)
                  .having((f) => f.message, 'message', endsWith(repair))
                  .having(
                    (f) => f.message.replaceAll(repair, ''),
                    'failure',
                    failure,
                  )
                  .having((f) => f.exitStatus, 'exit', 65),
            ),
            reason: '$bytes full: $full',
          );
        }
      }
    });

    test(
      'a settings path that is a folder refuses with the hand-repair wording',
      () async {
        final base = await _base({'proj/$settingsFilePath/keep': 'x'});

        expect(
          () => planAgentWrites(_inputs(base), full: true),
          throwsA(
            isA<MigrateFault>()
                .having((f) => f.file, 'file', settingsFilePath)
                .having((f) => f.message, 'message', contains('is not a file'))
                .having(
                  (f) => f.message,
                  'message',
                  contains('repair the file by hand'),
                ),
          ),
        );
      },
    );

    test('a hand-laid-out current settings file plans no write', () async {
      const current =
          '{\r\n\t"hooks": {\r\n\t\t"PostToolUse": [\r\n\t\t\t{\r\n'
          '\t\t\t\t"matcher": "Write|Edit",\r\n\t\t\t\t"hooks": [\r\n'
          '\t\t\t\t\t{"type": "command", "command": "specstone", '
          '"args": ["hook", "post-edit"]}\r\n\t\t\t\t]\r\n\t\t\t}\r\n'
          '\t\t],\r\n\t\t"PreToolUse": [\r\n\t\t\t{\r\n'
          '\t\t\t\t"matcher": "Bash|PowerShell",\r\n\t\t\t\t"hooks": [\r\n'
          '\t\t\t\t\t{"type": "command", '
          '"command": "specstone hook pre-shell"}\r\n\t\t\t\t]\r\n'
          '\t\t\t}\r\n\t\t]\r\n\t}\r\n}';
      final base = await _base({
        ...filesBut({settingsFilePath}),
        'proj/AGENTS.md': _inline(),
        'proj/.specstone/AGENT.md': agentMdText,
      });
      File(_real(base, settingsFilePath))
          .writeAsBytesSync(utf8.encode(current));

      final skills = planSkillAndAgentFiles(_inputs(base), full: true);

      expect(skills.writes, isEmpty);
      expect(skills.malformedSettings, isEmpty);
      expect(planAgentWrites(_inputs(base), full: true).paths, isEmpty);
      expect(planAgentWrites(_inputs(base), full: false).paths, isEmpty);
    });

    test('bytes that are not UTF-8 refuse the same', () async {
      final base = await _base({'proj/.keep': ''});
      File(_real(base, settingsFilePath))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync([0x7b, 0x22, 0xff, 0x22, 0x7d]);

      expect(
        () => planAgentWrites(_inputs(base), full: true),
        throwsA(
          isA<MigrateFault>().having((f) => f.file, 'file', settingsFilePath),
        ),
      );
    });

    test('a malformed file beside a malformed block names both', () async {
      final base = await _base({
        'proj/$settingsFilePath': 'nope',
        'proj/AGENTS.md': '<!-- BEGIN specstone v1.0.0 -->\nx\n',
      });

      expect(
        () => planAgentWrites(_inputs(base), full: true),
        throwsA(
          isA<MigrateFault>()
              .having((f) => f.file, 'first', 'AGENTS.md')
              .having((f) => f.more.map((more) => more.file), 'more', [
                settingsFilePath,
              ]),
        ),
      );
    });

    test('the plan hash follows the bytes of the file', () async {
      final base = await _base({
        ...filesBut({settingsFilePath}),
        'proj/$settingsFilePath': staleSettings,
      });
      String hashOf() {
        final inputs = PlanInputs(_at(base, 'proj/'))
          ..collect(() => planAgentWrites(_inputs(base), full: true));
        return planHashOf('plan', inputs);
      }

      final before = hashOf();
      File(
        _real(base, settingsFilePath),
      ).writeAsStringSync(staleSettings.replaceFirst('Bash(ls)', 'Bash(pwd)'));

      expect(hashOf(), isNot(before));
    });

    test('a Specstone handler the binary does not write is merged, never '
        'trashed', () async {
      final base = await _base({
        ...filesBut({settingsFilePath}),
        'proj/$settingsFilePath': staleSettings.replaceFirst(
          '"post-edit"',
          '"session-start"',
        ),
      });

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(plan.trash, isEmpty);
      expect(plan.trashFiles, isEmpty);
      expect(
        _writeAt(plan, settingsFilePath).text,
        isNot(contains('session-start')),
      );
    });
  });

  group('planAgentWrites with the Codex hooks file', () {
    const staleHooks =
        '{\n'
        '  "hooks": {\n'
        '    "PreToolUse": [\n'
        '      {\n'
        '        "matcher": "Bash",\n'
        '        "hooks": [\n'
        '          {"type": "command", "command": "ownertool check"}\n'
        '        ]\n'
        '      },\n'
        '      {\n'
        '        "matcher": "Bash|PowerShell",\n'
        '        "hooks": [\n'
        '          {"type": "command", "command": "specstone hook pre-shell"}\n'
        '        ]\n'
        '      }\n'
        '    ]\n'
        '  }\n'
        '}\n';

    /// Every skill, agent, and hook file as a run writes it, but for those of
    /// [skip].
    Map<String, String> filesBut(Set<String> skip, [String prefix = 'proj/']) =>
        {
          for (final MapEntry(:key, :value) in skillFileTexts().entries)
            if (!skip.contains(key)) '$prefix$key': value,
        };

    Map<String, String> settled(Map<String, String> files) => {
      ...files,
      'proj/AGENTS.md': _inline(),
      'proj/.specstone/AGENT.md': agentMdText,
    };

    /// Makes a `full: false` run take part through a Codex agent entry.
    void joinThroughCodexAgent(Directory base) {
      File(_real(base, '.codex/agents/specstone-x.toml'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('x');
    }

    test('a full run creates the file at the root beside the Codex agents, '
        'counted on the agent files line', () async {
      final base = await _base({'proj/.keep': ''});

      final plan = planAgentWrites(_inputs(base), full: true);

      final write = _writeAt(plan, codexHooksFilePath);
      expect(write.text, codexHooksFileText);
      expect(write.isNew, isTrue);
      expect(write.before, isNull);
      expect(write.isAtTop, isFalse);
      expect(plan.rootWrites, contains(write));
      expect(plan.writeSet, contains(_real(base, codexHooksFilePath)));
      expect(plan.line, 'agent files: ${2 + skillFileCount} files');
      expect(_paths(plan), containsAllInOrder(skillPaths()));
    });

    test(
      'a full run merges into a stale file and keeps the Owner handler',
      () async {
        final base = await _base({
          ...filesBut({codexHooksFilePath}),
          'proj/$codexHooksFilePath': staleHooks,
        });

        final plan = planAgentWrites(_inputs(base), full: true);

        final write = _writeAt(plan, codexHooksFilePath);
        expect(write.isNew, isFalse);
        expect(write.before, isNotNull);
        expect(write.text, contains('"ownertool check"'));
        expect(write.text, isNot(contains('Bash|PowerShell')));
        expect(write.text, contains('"matcher": "Bash"'));
        expect(plan.trash, isEmpty);
      },
    );

    test('a group in use plans the file only when it is not current', () async {
      final current = await _base(settled(filesBut({})));
      final missing = await _base(settled(filesBut({codexHooksFilePath})));
      final stale = await _base({
        ...settled(filesBut({codexHooksFilePath})),
        'proj/$codexHooksFilePath': staleHooks,
      });

      expect(planAgentWrites(_inputs(current), full: false).paths, isEmpty);
      expect(planAgentWrites(_inputs(missing), full: false).paths, [
        codexHooksFilePath,
      ]);
      expect(planAgentWrites(_inputs(stale), full: false).paths, [
        codexHooksFilePath,
      ]);
    });

    test('an opted-out group neither reads nor plans its hook file', () async {
      for (final (folder, hookPath) in [
        ('.codex/', codexHooksFilePath),
        ('.claude/', settingsFilePath),
      ]) {
        for (final text in [staleHooks, 'nope']) {
          final base = await _base({
            ...settled(
              filesBut({
                for (final path in skillPaths())
                  if (path.startsWith(folder)) path,
              }),
            ),
            'proj/$hookPath': text,
          });
          final inputs = PlanInputs(_at(base, 'proj/'));

          final plan = inputs.collect(
            () => planAgentWrites(_inputs(base), full: false),
          );

          expect(plan.paths, isEmpty, reason: '$hookPath $text');
          expect(inputs.lines, isNot(contains(hookPath)), reason: hookPath);
          expect(File(_real(base, hookPath)).readAsStringSync(), text);
        }
      }
    });

    test('a file at a repository top is a top write', () async {
      final base = await _base({
        ...settled(filesBut({})),
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/lib/']),
        full: false,
      );

      final write = _writeAt(plan, 'other/$codexHooksFilePath');
      expect(write.isAtTop, isTrue);
      expect(plan.topWrites, contains(write));
      expect(
        plan.rootWrites.map((write) => write.path),
        isNot(contains(write.path)),
      );
    });

    test('a listed top plans a stale file as the root does', () async {
      final base = await _base({
        ...settled(filesBut({})),
        ...filesBut({codexHooksFilePath}, 'proj/other/'),
        'proj/other/$codexHooksFilePath': staleHooks,
        'proj/other/.git/HEAD': 'ref\n',
        'proj/other/lib/a': '',
      });

      final plan = planAgentWrites(
        _inputs(base, code: ['proj/other/lib/'], roots: ['other']),
        full: false,
      );

      expect(_writeAt(plan, 'other/$codexHooksFilePath').isAtTop, isTrue);
    });

    test('a file no run can merge into refuses naming it with the parse '
        'failure and the hand-repair wording, dry run or not, and writes '
        'nothing', () async {
      const repair =
          '; repair the file by hand so it is one JSON object, then run the '
          'command again';
      final cases = <(List<int>?, Object)>[
        (utf8.encode('{"hooks": '), matches(RegExp(r'^[^;"]+ at offset \d+$'))),
        (utf8.encode('// c\n{}\n'), matches(RegExp(r'^[^;"]+ at offset \d+$'))),
        (utf8.encode('[]\n'), 'the top level is not a JSON object'),
        (utf8.encode('{"hooks": []}\n'), '"hooks" is not a JSON object'),
        (
          utf8.encode('{"hooks": {"PreToolUse": {}}}\n'),
          '"hooks.PreToolUse" is not an array',
        ),
        (const [0xff, 0xfe, 0x7b], 'the file is not valid UTF-8'),
        (null, 'it is not a file'),
      ];

      for (final (bytes, failure) in cases) {
        final base = await _base({'proj/.keep': ''});
        final target = _real(base, codexHooksFilePath);
        if (bytes == null) {
          Directory(target).createSync(recursive: true);
        } else {
          File(target)
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(bytes);
        }

        for (final full in [true, false]) {
          if (!full) joinThroughCodexAgent(base);

          expect(
            () => planAgentWrites(_inputs(base), full: full),
            throwsA(
              isA<MigrateFault>()
                  .having(
                    (f) => f.code,
                    'code',
                    MigrateFaultCode.agentBlockMalformed,
                  )
                  .having((f) => f.file, 'file', codexHooksFilePath)
                  .having((f) => f.message, 'message', endsWith(repair))
                  .having(
                    (f) => f.message.replaceAll(repair, ''),
                    'failure',
                    failure,
                  )
                  .having((f) => f.exitStatus, 'exit', 65),
            ),
            reason: '$bytes full: $full',
          );
        }
        if (bytes != null) expect(File(target).readAsBytesSync(), bytes);
      }
    });

    test(
      'a malformed file beside a malformed settings file names both',
      () async {
        final base = await _base({
          'proj/$settingsFilePath': 'nope',
          'proj/$codexHooksFilePath': 'nope',
        });

        expect(
          () => planAgentWrites(_inputs(base), full: true),
          throwsA(
            isA<MigrateFault>()
                .having((f) => f.file, 'first', settingsFilePath)
                .having((f) => f.more.map((more) => more.file), 'more', [
                  codexHooksFilePath,
                ]),
          ),
        );
      },
    );

    test('the plan hash follows the bytes of the file', () async {
      final base = await _base({
        ...filesBut({codexHooksFilePath}),
        'proj/$codexHooksFilePath': staleHooks,
      });
      String hashOf() {
        final inputs = PlanInputs(_at(base, 'proj/'))
          ..collect(() => planAgentWrites(_inputs(base), full: true));
        return planHashOf('plan', inputs);
      }

      final before = hashOf();
      File(_real(base, codexHooksFilePath))
          .writeAsStringSync(staleHooks.replaceFirst('ownertool', 'othertool'));

      expect(hashOf(), isNot(before));
    });

    test('a Specstone handler the binary does not write is merged, never '
        'trashed', () async {
      final base = await _base({
        ...filesBut({codexHooksFilePath}),
        'proj/$codexHooksFilePath': staleHooks.replaceFirst(
          'specstone hook pre-shell',
          'specstone hook session-start',
        ),
      });

      final plan = planAgentWrites(_inputs(base), full: true);

      expect(plan.trash, isEmpty);
      expect(plan.trashFiles, isEmpty);
      expect(
        _writeAt(plan, codexHooksFilePath).text,
        isNot(contains('session-start')),
      );
    });

    test('the stamp holds once a run writes the file, and stays as it was '
        'when the run leaves it', () async {
      final base = await _base({
        ...settled(filesBut({codexHooksFilePath})),
        'proj/$codexHooksFilePath': staleHooks,
      });
      final inputs = _inputs(base);
      final held = ReleaseVersion.tryParse('1.0.0');
      const nothingWritten = AgentWritePlan(
        rootWrites: [],
        topWrites: [],
        agentFileRoots: [],
        addedRoots: [],
        writeSet: {},
      );

      expect(
        agentFilesStampAfter(
          inputs,
          planAgentWrites(inputs, full: false),
          current: held,
        ).toString(),
        specstoneVersion,
      );
      expect(
        agentFilesStampAfter(inputs, nothingWritten, current: held),
        same(held),
      );
    });
  });

  group('agentFixDirectionOf', () {
    test('no stamp or one below the running Version picks '
        'migrate', () {
      expect(agentFixDirectionOf(null), AgentFixDirection.migrate);
      expect(
        agentFixDirectionOf(ReleaseVersion.tryParse('0.0.1')),
        AgentFixDirection.migrate,
      );
    });

    test('the running Version picks migrate', () {
      expect(agentFixDirectionOf(runningVersion), AgentFixDirection.migrate);
    });

    test('a dev stamp above the running Version picks upgrade', () {
      expect(
        agentFixDirectionOf(
          ReleaseVersion.tryParse('${versionAbove(specstoneVersion)}-dev.39'),
        ),
        AgentFixDirection.upgrade,
      );
    });

    test('a stamp above the running Version picks upgrade', () {
      expect(
        agentFixDirectionOf(
          ReleaseVersion.tryParse(versionAbove(specstoneVersion)),
        ),
        AgentFixDirection.upgrade,
      );
    });

    test('a dev stamp of the next line picks upgrade', () {
      expect(
        agentFixDirectionOf(
          ReleaseVersion.tryParse(devOfNextLine(specstoneVersion)),
        ),
        AgentFixDirection.upgrade,
      );
    }, skip: skipUnlessFullRelease(specstoneVersion));
  });

  group('stampRankOf', () {
    for (final (stamp, running, drift, rank) in [
      (null, '2.2.1', false, StampRank.below),
      ('2.3.0-dev.39', '2.2.1', false, StampRank.equal),
      ('2.3.0-dev.39', '2.2.1', true, StampRank.above),
      ('2.2.1', '2.3.0-dev.39', true, StampRank.equal),
      ('2.2.1', '2.2.1', true, StampRank.equal),
      ('2.2.0', '2.2.1', true, StampRank.below),
      ('3.0.0', '2.2.1', false, StampRank.above),
      ('2.4.0-dev.1', '2.2.1', false, StampRank.above),
      ('2.3.0-dev.39', '2.2.1-beta.1', false, StampRank.above),
    ]) {
      test('$stamp against $running${drift ? ' over a differing file' : ''} '
          'is ${rank.name}', () {
        expect(
          stampRankOf(
            stamp == null ? null : ReleaseVersion.tryParse(stamp),
            ReleaseVersion.tryParse(running)!,
            hasFileDrift: () => drift,
          ),
          rank,
        );
      });
    }

    test('reads the files only for the dev stamp of a pair', () {
      for (final (stamp, running) in [
        (null, '2.2.1'),
        ('2.2.1', '2.3.0-dev.39'),
        ('2.2.1', '2.2.1'),
        ('2.2.0', '2.2.1'),
        ('3.0.0', '2.2.1'),
        ('2.4.0-dev.1', '2.2.1'),
        ('2.3.0-dev.39', '2.2.1-beta.1'),
      ]) {
        stampRankOf(
          stamp == null ? null : ReleaseVersion.tryParse(stamp),
          ReleaseVersion.tryParse(running)!,
          hasFileDrift: () =>
              fail('read the files for $stamp against $running'),
        );
      }
    });
  });
}
