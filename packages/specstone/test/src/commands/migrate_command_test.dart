@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:specstone/src/command_runner.dart';
import 'package:specstone_core/src/templates/pack_floors.dart';
import 'package:specstone_core/src/templates/pack_version.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:specstone_core/src/version.dart';
import 'package:specstone_test_support/specstone_test_support.dart';
import 'package:test/test.dart';

import '../../../../specstone_core/test/helpers/git_repo.dart';
import '../../../../specstone_core/test/helpers/legacy_fixture.dart';
import '../../../../specstone_core/test/helpers/record_fixture.dart'
    show twinConfig;
import '../../../../specstone_core/test/helpers/shipped_pins.dart';
import '../../../../specstone_core/test/helpers/skill_files.dart';
import '../../../../specstone_core/test/helpers/temp_tree.dart';
import '../../../../specstone_core/test/helpers/upgrade_fixture.dart';
import '../../../../specstone_core/test/helpers/write_fixture.dart'
    show testHome;
import '../../helpers/built_cli.dart';
import '../../helpers/write_runner.dart';

Map<String, String> _bytesUnder(Directory root) => {
  for (final entity in root.listSync(recursive: true, followLinks: false))
    if (entity is File &&
        !entity.path.contains(
          '${Platform.pathSeparator}.git${Platform.pathSeparator}',
        ))
      entity.path: entity.readAsStringSync(),
};

/// Returns the hash on the `plan <hash>` line `migrate --dry-run` prints in
/// [root].
Future<String> _dryRunPlanHash(Directory root) async {
  final (:runner, :out, :err) = writeRunner(root);
  expect(await runner.run(['migrate', '--dry-run']), 0);
  final lines = out.toString().split('\n');
  return lines[lines.length - 3].substring('plan '.length);
}

/// The environment of a built-CLI run: the test home, which holds `acme`, as
/// `HOME` and `USERPROFILE`, with [extra] over it.
Map<String, String> _homeEnvironment([Map<String, String> extra = const {}]) =>
    {'HOME': testHome().path, 'USERPROFILE': testHome().path, ...extra};

void main() {
  test('migrate --dry-run prints the plan, writes nothing, and '
      'exits 0', () async {
    final root = (await upgradeFixture()).project;
    final before = _bytesUnder(root);
    final (:runner, :out, :err) = writeRunner(root);

    final status = await runner.run(['migrate', '--dry-run']);

    expect(status, 0);
    expect(err.toString(), isEmpty);
    expect(out.toString(), endsWith('dry run: nothing written\n'));
    expect(out.toString(), startsWith('pack upgrade: '));
    expect(_bytesUnder(root), before);
  }, skip: hasGit ? null : 'git is not available');

  test('migrate --dry-run at an interactive terminal exits 0, asks nothing, '
      'and writes nothing', () async {
    final root = (await upgradeFixture()).project;
    final before = _bytesUnder(root);
    final head = git(root, ['rev-parse', 'HEAD']).stdout;
    var asked = 0;
    final (:runner, :out, :err) = writeRunner(
      root,
      console: FakeConsole(
        stdinIsTerminal: true,
        stdoutIsTerminal: true,
        answers: ['y'],
        onReadLine: (_) => asked++,
      ),
    );

    expect(await runner.run(['migrate', '--dry-run']), 0);

    expect(asked, 0);
    expect(out.toString(), isNot(contains('apply? [y/N] ')));
    expect(out.toString(), endsWith('dry run: nothing written\n'));
    expect(_bytesUnder(root), before);
    expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  test(
    'a doc that cannot be read is output_not_writable, '
    'exit 73, naming the file, with nothing written',
    () async {
      final root = (await upgradeFixture(
        files: {'docs/prds/locked.md': '# Locked\n'},
      )).project;
      final locked = File('${root.path}/docs/prds/locked.md');
      final before = _bytesUnder(root);
      expect(Process.runSync('chmod', ['000', locked.path]).exitCode, 0);
      addTearDown(() => Process.runSync('chmod', ['644', locked.path]));
      final (:runner, :out, :err) = writeRunner(root);

      final status = await runner.run(['migrate', '--dry-run']);

      Process.runSync('chmod', ['644', locked.path]);
      expect(status, 73);
      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('locked.md'));
      expect(_bytesUnder(root), before);

      final hidden = File('${root.path}/docs/prds/hidden.md')
        ..writeAsStringSync('# Hidden\n');
      File('${root.path}/.git/info/exclude')
          .writeAsStringSync('/docs/prds/hidden.md\n', mode: FileMode.append);
      expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
      final head = git(root, ['rev-parse', 'HEAD']).stdout;
      final beforeApply = _bytesUnder(root);
      expect(Process.runSync('chmod', ['000', hidden.path]).exitCode, 0);
      addTearDown(() => Process.runSync('chmod', ['644', hidden.path]));
      final applying = writeRunner(
        root,
        console: FakeConsole(
          stdinIsTerminal: true,
          stdoutIsTerminal: true,
          answers: ['y'],
        ),
      );

      final applied = await applying.runner.run(['migrate']);

      Process.runSync('chmod', ['644', hidden.path]);
      expect(applied, 73, reason: applying.err.toString());
      expect(applying.err.toString(), contains('hidden.md'));
      expect(_bytesUnder(root), beforeApply);
      expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
      expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
    },
    skip: Platform.isWindows
        ? 'the file is made unreadable by chmod'
        : (hasGit ? null : 'git is not available'),
  );

  test('a docs-root file named with # is read as a file name, not a URI '
      'fragment', () async {
    final root = (await upgradeFixture(
      files: {'docs/prds/notes#draft.md': '# Notes\n'},
    )).project;
    final (:runner, :out, :err) = writeRunner(root);

    expect(
      await runner.run(['migrate', '--dry-run']),
      0,
      reason: err.toString(),
    );
    expect(out.toString(), endsWith('dry run: nothing written\n'));
  }, skip: hasGit ? null : 'git is not available');

  test('no project is project_not_found, exit 78', () async {
    final root = await writeTree({'notes.txt': 'x\n'});
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate']), 78);
    expect(out.toString(), isEmpty);
    expect(err.toString(), startsWith('no Specstone project'));
  });

  test('a run with no project, with and without --dry-run, leaves the folder '
      'tree byte for byte', () async {
    for (final flags in [
      ['migrate'],
      ['migrate', '--dry-run'],
    ]) {
      final root = await writeTree({
        'notes.txt': 'x\n',
        'docs/readme.md': '# Readme\n',
      });
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(flags), 78, reason: flags.join(' '));

      expect(err.toString(), startsWith('no Specstone project'));
      expect(_bytesUnder(root), before, reason: flags.join(' '));
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
    }
  });

  test('a folder holding only a legacy context doc is project_not_found, '
      'exit 78, for migrate, --dry-run, and --add, and the tree keeps its '
      'bytes', () async {
    for (final flags in [
      ['migrate'],
      ['migrate', '--dry-run'],
      ['migrate', '--add', 'agent-skills'],
    ]) {
      final root = await writeTree({
        'docs/prds/d01_context.md': '# D-01 — Context\n',
        'docs/specs/INDEX.md': '# Spec index\n',
      });
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(flags), 78, reason: flags.join(' '));

      expect(out.toString(), isEmpty, reason: flags.join(' '));
      expect(err.toString(), startsWith('no Specstone project'));
      expect(_bytesUnder(root), before, reason: flags.join(' '));
    }
  });

  test('a newer pin refuses before the run, exit 78, in '
      '--dry-run', () async {
    final root = await writeTree({
      '.specstone/config.yaml': 'packs:\n  prd-core: 99.0.0\n',
    });
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--dry-run']), 78);
    expect(out.toString(), isEmpty);
    expect(err.toString(), contains('prd-core'));
  });

  test('a newer pin beside an older one leaves the tree byte for byte, with '
      'and without --dry-run', () async {
    final home = await acmeHome();
    for (final flags in [
      ['migrate'],
      ['migrate', '--dry-run'],
    ]) {
      final root = await writeTree({
        '.specstone/config.yaml': 'packs:\n  prd-core: 99.0.0\n$acmeOldPinLine',
        'docs/notes.md': '# Notes\n',
      });
      final before = _bytesUnder(root);
      final out = StringBuffer();
      final err = StringBuffer();
      final runner = SpecstoneCommandRunner(
        out: out,
        err: err,
        templates: TemplateResolver(),
        workingDirectory: root,
        homeDirectory: home,
        console: FakeConsole(),
      );

      expect(await runner.run(flags), 78, reason: flags.join(' '));

      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('prd-core'));
      expect(_bytesUnder(root), before, reason: flags.join(' '));
    }
  });

  group('a shipped pin below its floor', () {
    for (final json in [false, true]) {
      test('migrate${json ? ' --json' : ''} prints the fault with its file '
          'and key, exit 78, and writes nothing', () async {
        final root = await writeTree({
          '.specstone/config.yaml': shippedPinsBelowFloor(),
          'docs/notes.md': '# Notes\n',
        });
        final before = _bytesUnder(root);
        final (:runner, :out, :err) = writeRunner(root);

        expect(await runner.run(['migrate', if (json) '--json']), 78);

        expect(out.toString(), isEmpty);
        expect(_bytesUnder(root), before);
        final floor = _floor.toString();
        final message =
            'prd-core ${_oneMinorBelow(floor)} is below $floor, the oldest '
            'version Specstone $specstoneVersion reads; migrate the project '
            'with Specstone 2.0.x first';
        if (json) {
          final error =
              (jsonDecode(err.toString()) as Map<String, Object?>)['error']!
                  as Map<String, Object?>;
          expect(error['code'], 'pack_pin_below_floor');
          expect(error['message'], message);
          expect(error['file'], '.specstone/config.yaml');
          expect(error['key'], 'packs.prd-core');
        } else {
          expect(
            err.toString(),
            contains('.specstone/config.yaml: packs.prd-core: $message'),
          );
        }
      });
    }
  });

  group('an agent_files_version above the running Version', () {
    final above = versionAbove(specstoneVersion);
    final config = '${shippedPinsConfig()}agent_files_version: $above\n';

    for (final flags in [
      ['migrate', '--dry-run'],
      ['migrate'],
    ]) {
      test('refuses agent_files_newer, exit 78, writes nothing, in '
          '${flags.join(' ')}', () async {
        final root = await writeTree({
          '.specstone/config.yaml': config,
          '.specstone/AGENT.md': 'other bytes\n',
        });
        final before = _bytesUnder(root);
        final (:runner, :out, :err) = writeRunner(root);

        expect(await runner.run(flags), 78);
        expect(out.toString(), isEmpty);
        expect(
          err.toString(),
          allOf(
            contains('.specstone/config.yaml: agent_files_version: '),
            contains('written by Specstone $above'),
            contains('this Specstone is $specstoneVersion; upgrade it'),
            endsWith(
              'run: specstone upgrade\nrun: specstone ${flags.join(' ')}\n',
            ),
          ),
        );
        expect(_bytesUnder(root), before);
      });
    }

    test('with a newer pin too, the pin refuses first', () async {
      final root = await writeTree({
        '.specstone/config.yaml':
            'packs:\n  prd-core: 99.0.0\nagent_files_version: $above\n',
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--dry-run']), 78);
      expect(err.toString(), contains('prd-core'));
      expect(err.toString(), isNot(contains('agent_files_version')));
    });

    test('a stamp at or below the running Version still prints nothing to '
        'migrate', () async {
      final root = await writeTree({
        '.specstone/config.yaml':
            '${shippedPinsConfig()}'
            'agent_files_version: 0.0.1\n',
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate']), 0);
      expect(out.toString(), contains('nothing to migrate'));
    });
  });

  test('migrate --plan <hash> over a dirty tree is working_tree_dirty, '
      'exit 75', () async {
    final root = (await upgradeFixture()).project;
    File('${root.path}/notes.txt').writeAsStringSync('x\n');
    final hash = await _dryRunPlanHash(root);
    final before = _bytesUnder(root);
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--yes', '--plan', hash]), 75);
    expect(err.toString(), contains('uncommitted changes'));
    expect(_bytesUnder(root), before);
  }, skip: hasGit ? null : 'git is not available');

  test('migrate --dry-run outside a git work tree is '
      'git_work_tree_required, exit 78, with no plan', () async {
    acmeInTestHome();
    final root = await writeTree(upgradeFiles());
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--dry-run']), 78);
    expect(out.toString(), isEmpty);
    expect(err.toString(), contains('not in a git work tree'));
  }, skip: hasGit ? null : 'git is not available');

  test('migrate --json prints a refusal as a fault object printed to stderr '
      'with warnings', () async {
    acmeInTestHome();
    final root = await writeTree(upgradeFiles());
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--dry-run', '--json']), 78);

    expect(out.toString(), isEmpty);
    final object = jsonDecode(err.toString()) as Map<String, Object?>;
    expect(
      (object['error']! as Map<String, Object?>)['code'],
      'git_work_tree_required',
    );
    expect(object['warnings'], <Object?>[]);
  }, skip: hasGit ? null : 'git is not available');

  group('--out', () {
    for (final json in [false, true]) {
      test('migrate --dry-run${json ? ' --json' : ''} --out saves the plan '
          'and its hash line and writes no doc', () async {
        final root = (await upgradeFixture()).project;
        final call = ['migrate', '--dry-run', if (json) '--json'];
        final (runner: plain, out: printed, err: _) = writeRunner(root);
        expect(await plain.run(call), 0);
        final before = _bytesUnder(root);
        final head = git(root, ['rev-parse', 'HEAD']).stdout;

        final (:runner, :out, :err) = writeRunner(root);
        expect(await runner.run([...call, '--out', 'plan.txt']), 0);

        expect(err.toString(), isEmpty);
        final saved = File('${root.path}/plan.txt');
        expect(saved.readAsStringSync(), printed.toString());
        if (json) {
          expect(jsonDecode(out.toString()), containsPair('lines', isA<int>()));
          expect(
            (jsonDecode(saved.readAsStringSync())
                as Map<String, Object?>)['plan'],
            contains('plan '),
          );
        } else {
          expect(
            out.toString(),
            matches(RegExp(r'^==> migrate: \d+ lines, \d+ tokens · ')),
          );
          expect(
            saved.readAsStringSync(),
            matches(RegExp(r'plan [0-9a-f]{12}\ndry run: nothing written\n$')),
          );
        }
        saved.deleteSync();
        expect(_bytesUnder(root), before);
        expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
      }, skip: hasGit ? null : 'git is not available');
    }

    for (final (name, args) in [
      ('migrate --out', ['migrate', '--out', 'gone.txt']),
      (
        'migrate --yes --plan <hash> --out',
        ['migrate', '--yes', '--plan', '1a2b3c4d5e6f', '--out', 'gone.txt'],
      ),
    ]) {
      test('$name is argument_invalid and changes no doc', () async {
        final root = (await upgradeFixture()).project;
        final before = _bytesUnder(root);
        final head = git(root, ['rev-parse', 'HEAD']).stdout;
        final (:runner, :out, :err) = writeRunner(root);

        expect(await runner.run(args), 64);

        expect(out.toString(), isEmpty);
        expect(err.toString(), '--out goes with --dry-run\n');
        expect(File('${root.path}/gone.txt').existsSync(), isFalse);
        expect(_bytesUnder(root), before);
        expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
      }, skip: hasGit ? null : 'git is not available');
    }

    test('migrate --json --out is an argument_invalid fault object', () async {
      final root = await writeTree(upgradeFiles());
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--json', '--out', 'gone.txt']), 64);

      expect(out.toString(), isEmpty);
      final object = jsonDecode(err.toString()) as Map<String, Object?>;
      expect(
        (object['error']! as Map<String, Object?>)['code'],
        'argument_invalid',
      );
    });
  });

  group('a refused dry run names its code', () {
    final shipped = shippedPinsConfig();
    for (final (name, files, code, status, extra) in [
      (
        'pack_pin_newer',
        {'.specstone/config.yaml': 'packs:\n  prd-core: 99.0.0\n'},
        'pack_pin_newer',
        78,
        <String>[],
      ),
      (
        'pack_version_invalid',
        {'.specstone/config.yaml': 'packs:\n  prd-core: 1.2\n'},
        'pack_version_invalid',
        78,
        <String>[],
      ),
      (
        'missing_key',
        {'.specstone/config.yaml': '# empty\n'},
        'missing_key',
        78,
        <String>[],
      ),
      (
        'unknown_key',
        {'.specstone/config.yaml': '${shipped}spec_packs: [x]\n'},
        'unknown_key',
        78,
        <String>[],
      ),
      (
        'unknown_value',
        {'.specstone/config.yaml': '${shipped}code_root: 3\n'},
        'unknown_value',
        78,
        <String>[],
      ),
      (
        'pack_not_found',
        {'.specstone/config.yaml': shipped},
        'pack_not_found',
        78,
        ['--add', 'nope'],
      ),
      (
        'agent_block_malformed',
        {
          ...upgradeFiles(),
          ...skillFileTexts(),
          '.claude/settings.json': '{"hooks": []}',
        },
        'agent_block_malformed',
        65,
        <String>[],
      ),
      (
        'agent_block_malformed from unparseable settings',
        {
          ...upgradeFiles(),
          ...skillFileTexts(),
          '.claude/settings.json': '{ not json',
        },
        'agent_block_malformed',
        65,
        <String>[],
      ),
      (
        'upgrade_collision',
        {
          '.specstone/config.yaml': twinConfig(),
          'docs/specs/TECH_STACK.md': '---\ndraft: true\n---\n# Old\n',
          'docs/specs/flutter/TECH_STACK.md': '---\ndraft: true\n---\n# Held\n',
        },
        'upgrade_collision',
        65,
        <String>[],
      ),
    ]) {
      test(
        '$name exits $status with the code on stderr and writes nothing',
        () async {
          if (files.containsKey(acmeRunbookPath)) acmeInTestHome();
          final root = await gitFixture(files);
          final before = _bytesUnder(root);
          final (:runner, :out, :err) = writeRunner(root);

          expect(
            await runner.run(['migrate', '--dry-run', '--json', ...extra]),
            status,
            reason: err.toString(),
          );

          expect(out.toString(), isEmpty);
          final object = jsonDecode(err.toString()) as Map<String, Object?>;
          expect((object['error']! as Map<String, Object?>)['code'], code);
          expect(_bytesUnder(root), before);
        },
        skip: hasGit ? null : 'git is not available',
      );
    }
  });

  test('override_dangling exits 78 with the code on stderr and writes '
      'nothing, over an upgrade with a personal home', () async {
    final home = await acmeHome();
    final root = await gitFixture({
      '.specstone/config.yaml': '${shippedPinsConfig()}$acmeOldPinLine',
      '.specstone/templates/ghost.yaml':
          'id: ghost\nsections:\n  - {id: body, header: Body}\n',
    });
    final before = _bytesUnder(root);
    final out = StringBuffer();
    final err = StringBuffer();
    final runner = SpecstoneCommandRunner(
      out: out,
      err: err,
      templates: TemplateResolver(),
      workingDirectory: root,
      homeDirectory: home,
      console: FakeConsole(),
    );

    expect(
      await runner.run(['migrate', '--dry-run', '--json']),
      78,
      reason: err.toString(),
    );

    expect(out.toString(), isEmpty);
    final object = jsonDecode(err.toString()) as Map<String, Object?>;
    expect(
      (object['error']! as Map<String, Object?>)['code'],
      'override_dangling',
    );
    expect(_bytesUnder(root), before);
  }, skip: hasGit ? null : 'git is not available');

  group('the old plugin line', () {
    const on = '{"enabledPlugins": {"specstone@specstone": true}}';
    const message =
        'specstone: the Specstone plugin for Claude Code is still on; its '
        'hook now comes from .claude/settings.json; uninstall it\n'
        'run: claude plugin uninstall specstone@specstone';
    const line = '⚠️ WARNING: $message\n';

    Future<Directory> configured(Map<String, String> files) =>
        writeTree({'.specstone/config.yaml': shippedPinsConfig(), ...files});

    for (final args in [
      ['migrate'],
      ['migrate', '--dry-run'],
    ]) {
      for (final file in [
        '.claude/settings.json',
        '.claude/settings.local.json',
      ]) {
        test('${args.join(' ')} prints it once when $file enables the plugin, '
            'with the exit status of the run', () async {
          final root = await configured({file: on});
          final (:runner, :out, :err) = writeRunner(root);

          expect(await runner.run(args), 0);

          expect(out.toString(), 'nothing to migrate\n');
          expect(err.toString(), line);
        });
      }
    }

    test('the home settings file enables it', () async {
      final root = await configured({});
      final (:runner, :out, :err) = writeRunner(root);
      final home = testHome();
      File('${home.path}/.claude/settings.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(on);

      expect(await runner.run(['migrate']), 0);

      expect(err.toString(), line);
    });

    test(r'$CLAUDE_CONFIG_DIR wins over the home folder', () async {
      final root = await configured({});
      final config = await writeTree({'settings.json': on});
      final home = testHome();
      File('${home.path}/.claude/settings.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(on);

      final off = await writeTree({'settings.json': '{}'});
      final withOff = writeRunner(
        root,
        environment: {'CLAUDE_CONFIG_DIR': off.path},
      );
      final withOn = writeRunner(
        root,
        environment: {'CLAUDE_CONFIG_DIR': config.path},
      );

      expect(await withOff.runner.run(['migrate']), 0);
      expect(await withOn.runner.run(['migrate']), 0);

      expect(withOff.err.toString(), isEmpty);
      expect(withOn.err.toString(), line);
    });

    for (final (name, text) in [
      ('off', '{"enabledPlugins": {"specstone@specstone": false}}'),
      ('absent', '{}'),
      ('unparseable', '{ not json'),
    ]) {
      test('no line when the plugin is $name in every file', () async {
        final root = await configured({'.claude/settings.local.json': text});
        final (:runner, :out, :err) = writeRunner(root);

        expect(await runner.run(['migrate']), 0);

        expect(err.toString(), isEmpty);
      });
    }

    test('no other command reads the old plugin settings, even with the '
        'plugin on', () async {
      final home = testHome();
      File('${home.path}/.claude/settings.json')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(on);
      final config = await writeTree({'settings.json': on});
      for (final args in [
        ['check'],
        ['upgrade'],
        ['structure'],
      ]) {
        final root = await configured({
          '.claude/settings.json': on,
          '.claude/settings.local.json': on,
        });
        for (final environment in [
          <String, String>{},
          {'CLAUDE_CONFIG_DIR': config.path},
        ]) {
          final (:runner, :out, :err) = writeRunner(
            root,
            environment: environment,
          );

          await runner.run(args);

          final reason = '${args.join(' ')} $environment';
          expect(
            err.toString(),
            isNot(contains('plugin for Claude Code')),
            reason: reason,
          );
          expect(
            err.toString(),
            isNot(contains('specstone@specstone')),
            reason: reason,
          );
        }
      }
    });

    test('it keeps a nonzero exit status of the run', () async {
      acmeInTestHome();
      final root = await writeTree({
        ...upgradeFiles(),
        '.claude/settings.local.json': on,
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--dry-run']), 78);

      expect(err.toString(), startsWith(line));
      expect(err.toString(), contains('not in a git work tree'));
    });

    test('migrate --json puts a warning raised before a refusal into the '
        'fault object', () async {
      acmeInTestHome();
      final root = await writeTree({
        ...upgradeFiles(),
        '.claude/settings.local.json': on,
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--dry-run', '--json']), 78);

      expect(out.toString(), isEmpty);
      final object = jsonDecode(err.toString()) as Map<String, Object?>;
      expect(
        (object['error']! as Map<String, Object?>)['code'],
        'git_work_tree_required',
      );
      expect(object['warnings'], [message]);
    });

    test('migrate --json usage error prints a logged warning as a text '
        'line', () async {
      final root = await configured({'.claude/settings.local.json': on});
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--json', '--add', 'prd-core']), 64);

      expect(out.toString(), isEmpty);
      expect(err.toString(), startsWith(line));
      expect(err.toString(), contains('prd-core is already pinned'));
    });

    for (final (name, args, settings) in [
      ('--dry-run', ['migrate', '--dry-run'], '{"hooks": []}'),
      (
        '--yes --plan',
        ['migrate', '--yes', '--plan', '000000000000'],
        '{ not json',
      ),
    ]) {
      test('migrate $name refuses a malformed settings file, exit 65, '
          'writing nothing', () async {
        final root = (await upgradeFixture(
          files: {...skillFileTexts(), '.claude/settings.json': settings},
        )).project;
        final before = _bytesUnder(root);
        final (:runner, :out, :err) = writeRunner(root);

        expect(await runner.run(args), 65);

        expect(out.toString(), isEmpty);
        expect(err.toString(), contains('.claude/settings.json'));
        expect(_bytesUnder(root), before);
      }, skip: hasGit ? null : 'git is not available');
    }
  });

  test('migrate takes no argument', () async {
    final root = await writeTree(upgradeFiles());
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', 'docs']), 64);
    expect(out.toString(), isEmpty);
  });

  test('migrate --yes with --dry-run is a usage error, exit 64', () async {
    final root = await writeTree(upgradeFiles());
    final before = _bytesUnder(root);
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--yes', '--dry-run']), 64);
    expect(out.toString(), isEmpty);
    expect(err.toString(), startsWith('--yes cannot go with --dry-run.\n'));
    expect(_bytesUnder(root), before);
  });

  for (final (args, message) in [
    (
      ['--yes'],
      '--yes needs --plan <hash>, the plan line of the dry run.\n'
          'run: specstone migrate --dry-run',
    ),
    (['--plan', '1a2b3c4d5e6f'], '--plan goes only with --yes.'),
  ]) {
    test('migrate ${args.join(' ')} is a usage error, exit 64', () async {
      final root = await writeTree(upgradeFiles());
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', ...args]), 64);
      expect(out.toString(), isEmpty);
      expect(err.toString(), startsWith('$message\n'));
      expect(_bytesUnder(root), before);
    });
  }

  test('migrate --yes --plan with a stale hash prints the plan, '
      'exits 75, and writes nothing', () async {
    final root = (await upgradeFixture()).project;
    final head = git(root, ['rev-parse', 'HEAD']).stdout;
    final (:runner, :out, :err) = writeRunner(root);

    expect(
      await runner.run(['migrate', '--yes', '--plan', '000000000000']),
      75,
    );
    expect(out.toString(), startsWith('pack upgrade: '));
    expect(
      err.toString(),
      'the plan is not the one the Owner saw in the dry run; show the new dry '
      'run to the Owner and ask for a new ok\n'
      'run: specstone migrate --dry-run\n',
    );
    expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  group('a project pinned below this Specstone', () {
    Future<Directory> pinned() =>
        writeTree({'.specstone/config.yaml': shippedPinsAtFloor()});

    test('a refusal ends with the migrate dry run as a run line', () async {
      final (:runner, :out, :err) = writeRunner(await pinned());

      expect(await runner.run(['guide', 'fr']), isNonZero);

      expect(
        err.toString().trimRight().split('\n').last,
        'run: specstone migrate --dry-run',
      );
      expect(err.toString(), isNot(contains('Run: specstone')));
    });

    test('a refusal under --json holds the run array', () async {
      final (:runner, :out, :err) = writeRunner(await pinned());

      expect(await runner.run(['guide', 'fr', '--json']), isNonZero);

      final error =
          (jsonDecode(err.toString()) as Map<String, Object?>)['error']!
              as Map<String, Object?>;
      expect(error['code'], 'pack_pin_older');
      expect(error['message'], isNot(contains('specstone migrate')));
      expect(error['run'], ['specstone migrate --dry-run']);
    });
  });

  test('a refused migrate prints run: with the command as given', () async {
    final root = (await upgradeFixture()).project;
    final hash = await _dryRunPlanHash(root);
    File('${root.path}/notes.txt').writeAsStringSync('dirty\n');
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--yes', '--plan', hash]), 75);

    expect(
      err.toString(),
      'the repository that holds the docs has uncommitted changes; commit or '
      'stash them\nrun: specstone migrate --yes --plan $hash\n',
    );
  }, skip: hasGit ? null : 'git is not available');

  test(
    'a refused migrate under --json holds run in its error object',
    () async {
      final root = (await upgradeFixture()).project;
      final hash = await _dryRunPlanHash(root);
      File('${root.path}/notes.txt').writeAsStringSync('dirty\n');
      final (:runner, :out, :err) = writeRunner(root);

      expect(
        await runner.run(['migrate', '--yes', '--plan', hash, '--json']),
        75,
      );

      final error =
          (jsonDecode(err.toString()) as Map<String, Object?>)['error']!
              as Map<String, Object?>;
      expect(error['code'], 'working_tree_dirty');
      expect(error['message'], isNot(contains('run')));
      expect(error['run'], ['specstone migrate --yes --plan $hash --json']);
    },
    skip: hasGit ? null : 'git is not available',
  );

  test("migrate --yes --plan with the dry run's hash applies the plan "
      'with no terminal and no prompt', () async {
    final root = (await upgradeFixture()).project;
    final hash = await _dryRunPlanHash(root);
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--yes', '--plan', hash]), 0);
    expect(err.toString(), isEmpty);
    expect(out.toString(), isNot(contains('apply? [y/N] ')));
    final subjects = (git(root, ['log', '--format=%s']).stdout as String)
        .trim()
        .split('\n');
    expect(subjects.take(2), [
      'upgrade pack pins',
      'move docs to their new pack paths',
    ]);
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  test('migrate --yes --plan at an interactive terminal applies the plan and '
      'shows no prompt', () async {
    final root = (await upgradeFixture()).project;
    final hash = await _dryRunPlanHash(root);
    var asked = 0;
    final (:runner, :out, :err) = writeRunner(
      root,
      console: FakeConsole(
        stdinIsTerminal: true,
        stdoutIsTerminal: true,
        onReadLine: (_) => asked++,
      ),
    );

    expect(await runner.run(['migrate', '--yes', '--plan', hash]), 0);

    expect(asked, 0);
    expect(out.toString(), isNot(contains('apply? [y/N] ')));
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  test(
    'migrate --dry-run --json prints the plan as one object holding its '
    'text, closed by its hash line, and every path list, and nothing else',
    () async {
      final root = (await upgradeFixture(
        files: {
          acmeRunbookPath: acmeRunbookText.replaceFirst('Run it.', 'Run it.  '),
        },
      )).project;
      final hash = await _dryRunPlanHash(root);
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--dry-run', '--json']), 0);

      final object = jsonDecode(out.toString()) as Map<String, Object?>;
      expect(object, isNot(contains('planHash')));
      expect(object['plan'], startsWith('pack upgrade: acme 1.0.0 -> 1.1.0'));
      expect(object['plan'], endsWith('plan $hash\n'));
      expect(object['formatLayout'], ['prds/ops/deploy/RUNBOOK.md']);
      expect(object.keys, containsAll(['agentFiles', 'steps']));
      const moveStep =
          'move_file runbook prds/runbooks/{slug}/RUNBOOK.md -> '
          'prds/ops/{slug}/RUNBOOK.md';
      expect(
        [for (final step in object['steps']! as List) (step as Map)['step']],
        [moveStep, 'rename_section runbook steps -> procedure'],
      );
      expect(object['warnings'], <Object?>[]);
      expect(err.toString(), isEmpty);
      expect(_bytesUnder(root), before);
    },
    skip: hasGit ? null : 'git is not available',
  );

  test('migrate --yes --plan --json applies the run, prints one object, and '
      'ends its notes with the closing count', () async {
    final root = (await upgradeFixture()).project;
    final hash = await _dryRunPlanHash(root);
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['migrate', '--yes', '--plan', hash, '--json']), 0);

    final object = jsonDecode(out.toString()) as Map<String, Object?>;
    expect(object['plan'], startsWith('pack upgrade: '));
    expect(object['warnings'], <Object?>[]);
    expect(object['run'], ['specstone check']);
    expect(
      err.toString().trim().split('\n').reversed.take(2).toList().reversed,
      [matches(r'^check: \d+ findings left$'), 'run: specstone check'],
    );
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  test(
    'a committed edit to a doc between the dry run and '
    'migrate --yes --plan exits 75, plan_mismatch, and writes nothing',
    () async {
      final root = (await upgradeFixture()).project;
      final hash = await _dryRunPlanHash(root);
      File('${root.path}/$acmeRunbookPath')
          .writeAsStringSync('${acmeRunbookText}More.\n');
      commitAll(root, 'edit a doc');
      final head = git(root, ['rev-parse', 'HEAD']).stdout;
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--yes', '--plan', hash]), 75);

      expect(
        err.toString(),
        startsWith('the plan is not the one the Owner saw'),
      );
      expect(git(root, ['rev-parse', 'HEAD']).stdout, head);
      expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
    },
    skip: hasGit ? null : 'git is not available',
  );

  test(
    'a refused commit '
    'exits 75, and '
    'the next migrate at a terminal resumes with no answer',
    () async {
      final root = (await upgradeFixture()).project;
      final hook = File('${root.path}/.git/hooks/pre-commit')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('#!/bin/sh\necho "lint failed" >&2\nexit 1\n');
      expect(Process.runSync('chmod', ['755', hook.path]).exitCode, 0);
      final first = writeRunner(
        root,
        console: FakeConsole(
          stdinIsTerminal: true,
          stdoutIsTerminal: true,
          answers: ['y'],
        ),
      );

      expect(await first.runner.run(['migrate']), 75);
      expect(
        first.err.toString(),
        'git commit failed: lint failed; fix the cause, then finish the run '
        'at an interactive terminal, or with --yes after the '
        "Owner's ok in the chat\n"
        'run: specstone migrate\n',
      );

      hook.deleteSync();
      final second = writeRunner(
        root,
        console: FakeConsole(stdinIsTerminal: true, stdoutIsTerminal: true),
      );

      expect(await second.runner.run(['migrate']), 0);
      expect(second.err.toString(), isEmpty);
      expect(second.out.toString(), startsWith('pending migration: '));
      final subjects = (git(root, ['log', '--format=%s']).stdout as String)
          .trim()
          .split('\n');
      expect(subjects.take(2), [
        'upgrade pack pins',
        'move docs to their new pack paths',
      ]);
      expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
    },
    skip: Platform.isWindows
        ? 'the hook is a sh script'
        : (hasGit ? null : 'git is not available'),
  );

  test("an Agent's shell without --yes gets the plan and "
      'exit 77 naming both ways', () async {
    final root = (await upgradeFixture()).project;
    final (:runner, :out, :err) = writeRunner(
      root,
      console: FakeConsole(stdinIsTerminal: false),
    );

    expect(await runner.run(['migrate']), 77);
    expect(out.toString(), startsWith('pack upgrade: '));
    expect(
      err.toString(),
      'migrate applies only at an interactive terminal, or with --yes after '
      "the Owner's ok in the chat\n"
      'run: specstone migrate\n',
    );
    expect(git(root, ['status', '--porcelain']).stdout, isEmpty);
  }, skip: hasGit ? null : 'git is not available');

  test('a terminal on only stdin or only stdout still refuses '
      'owner_terminal_required, exit 77', () async {
    for (final (name, console) in [
      (
        'only stdin',
        FakeConsole(stdinIsTerminal: true, stdoutIsTerminal: false),
      ),
      (
        'only stdout',
        FakeConsole(stdinIsTerminal: false, stdoutIsTerminal: true),
      ),
    ]) {
      final root = (await upgradeFixture()).project;
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root, console: console);

      expect(await runner.run(['migrate']), 77, reason: name);

      expect(out.toString(), startsWith('pack upgrade: '));
      expect(out.toString(), isNot(contains('apply? [y/N] ')));
      expect(
        err.toString(),
        'migrate applies only at an interactive terminal, or with --yes after '
        "the Owner's ok in the chat\n"
        'run: specstone migrate\n',
      );
      expect(_bytesUnder(root), before);
    }
  }, skip: hasGit ? null : 'git is not available');

  group('under an exported git repository variable', () {
    late String binary;
    setUpAll(() async {
      binary = await buildSpecstone();
    });

    Future<Directory> otherRepoWithUntrackedFile() async {
      final other = await writeTree({'untracked.txt': 'not committed\n'});
      expect(git(other, ['init', '-q']).exitCode, 0);
      return other;
    }

    test('migrate --dry-run plans the repository of its own folder and leaves '
        'the other one alone', () async {
      final root = (await upgradeFixture()).project;
      final other = await otherRepoWithUntrackedFile();
      final before = _bytesUnder(other);

      final shown = await runSpecstone(
        binary,
        ['migrate', '--dry-run'],
        workingDirectory: root.path,
        environment: _homeEnvironment({
          'GIT_DIR': '${other.path}/.git',
          'GIT_WORK_TREE': other.path,
        }),
      );

      expect(shown.exitCode, 0, reason: '${shown.stderr}');
      expect(shown.stdout, startsWith('pack upgrade: '));
      expect(shown.stdout, matches(RegExp(r'\nplan [0-9a-f]{12}\n')));
      expect(_bytesUnder(other), before);
      expect(
        git(other, ['status', '--porcelain']).stdout,
        '?? untracked.txt\n',
      );
    });

    test('a bare migrate without a terminal passes the git checks of its own '
        'folder and exits 77', () async {
      final root = (await upgradeFixture()).project;
      final other = await otherRepoWithUntrackedFile();

      final shown = await runSpecstone(
        binary,
        ['migrate'],
        workingDirectory: root.path,
        environment: _homeEnvironment({
          'GIT_DIR': '${other.path}/.git',
          'GIT_WORK_TREE': other.path,
        }),
      );

      expect(shown.exitCode, 77, reason: '${shown.stderr}');
      expect(shown.stdout, startsWith('pack upgrade: '));
    });

    test(
      'migrate --dry-run works under a GIT_DIR that names no folder',
      () async {
        final root = (await upgradeFixture()).project;

        final shown = await runSpecstone(
          binary,
          ['migrate', '--dry-run'],
          workingDirectory: root.path,
          environment: _homeEnvironment({'GIT_DIR': '/nonexistent'}),
        );

        expect(shown.exitCode, 0, reason: '${shown.stderr}');
        expect(shown.stdout, startsWith('pack upgrade: '));
      },
    );

    test(
      'migrate --dry-run never starts a git found in its '
      'own folder through a "." PATH entry',
      () async {
        final root = (await upgradeFixture()).project;
        final marker = '${(await writeTree({})).path}/ran';
        final planted = File('${root.path}/git')
          ..writeAsStringSync('#!/bin/sh\n: > "$marker"\nexit 1\n');
        expect(Process.runSync('chmod', ['755', planted.path]).exitCode, 0);
        File('${root.path}/.git/info/exclude')
            .writeAsStringSync('/git\n', mode: FileMode.append);

        final shown = await runSpecstone(
          binary,
          ['migrate', '--dry-run'],
          workingDirectory: root.path,
          environment: _homeEnvironment({
            'PATH': '.:${Platform.environment['PATH']}',
          }),
        );

        expect(shown.exitCode, 0, reason: '${shown.stderr}');
        expect(shown.stdout, startsWith('pack upgrade: '));
        expect(File(marker).existsSync(), isFalse);
      },
      skip: Platform.isWindows
          ? 'the planted git is a POSIX shell script'
          : null,
    );

    // CreateProcessW looks in the current folder before any PATH entry, so a
    // start of the bare name `git` would run this copy of the Specstone binary.
    test('migrate --dry-run never starts a git.exe found in '
        'its own folder', () async {
      final root = (await upgradeFixture()).project;
      File(binary).copySync('${root.path}/git.exe');
      File('${root.path}/.git/info/exclude')
          .writeAsStringSync('/git.exe\n', mode: FileMode.append);

      final shown = await runSpecstone(
        binary,
        ['migrate', '--dry-run'],
        workingDirectory: root.path,
        environment: _homeEnvironment(),
      );

      expect(shown.exitCode, 0, reason: '${shown.stderr}');
      expect(shown.stdout, startsWith('pack upgrade: '));
    }, skip: Platform.isWindows ? null : 'CreateProcessW searches the folder');

    test(
      'migrate --dry-run refuses git_work_tree_required, exit 78, when git '
      'cannot list its repository variables',
      () async {
        final root = (await upgradeFixture()).project;
        final realGit = (Process.runSync('which', ['git']).stdout as String)
            .trim();
        final stub = await writeTree({
          'git': [
            '#!/bin/sh',
            r'case "$*" in',
            "  *--local-env-vars*) echo 'fatal: boom' >&2; exit 128 ;;",
            'esac',
            'exec "$realGit" "\$@"',
            '',
          ].join('\n'),
        });
        expect(
          Process.runSync('chmod', ['755', '${stub.path}/git']).exitCode,
          0,
        );

        final shown = await runSpecstone(
          binary,
          ['migrate', '--dry-run'],
          workingDirectory: root.path,
          environment: _homeEnvironment({
            'PATH': '${stub.path}:${Platform.environment['PATH']}',
          }),
        );

        expect(shown.exitCode, 78, reason: '${shown.stderr}');
        expect(shown.stdout, isEmpty);
        expect(shown.stderr, contains('not in a git work tree'));
      },
      skip: Platform.isWindows ? 'the stub git is a POSIX shell script' : null,
    );

    test(
      'a failed git list query ends the refusal with the reason git cannot '
      'start',
      () async {
        final root = (await upgradeFixture()).project;
        final realGit = (Process.runSync('which', ['git']).stdout as String)
            .trim();
        final stub = await writeTree({
          'git': [
            '#!/bin/sh',
            r'case "$*" in',
            "  *--local-env-vars*) echo 'fatal: boom' >&2; exit 128 ;;",
            'esac',
            'exec "$realGit" "\$@"',
            '',
          ].join('\n'),
        });
        expect(
          Process.runSync('chmod', ['755', '${stub.path}/git']).exitCode,
          0,
        );

        final shown = await runSpecstone(
          binary,
          ['migrate'],
          workingDirectory: root.path,
          environment: _homeEnvironment({
            'PATH': '${stub.path}:${Platform.environment['PATH']}',
          }),
        );

        expect(shown.exitCode, 78, reason: '${shown.stderr}');
        expect(shown.stdout, isEmpty);
        expect(
          shown.stderr,
          endsWith('; git cannot start: fatal: boom\nrun: specstone migrate\n'),
        );
      },
      skip: Platform.isWindows ? 'the stub git is a POSIX shell script' : null,
    );
  }, skip: hasGit ? null : 'git is not available');

  group('the matrix fold pass', () {
    const recordPath = '.specstone/records/f01_login/IMPLEMENTATION.md';
    const foldedRow =
        '- email_login/validate_credentials: `rejects a wrong key`, '
        '`rejects an empty key`';

    Future<Directory> foldRoot() => gitFixture({
      '.specstone/config.yaml':
          '${shippedPinsConfig()}verification_coverage: fr\n',
      'docs/prds/features/f01_login/FEATURE.md': '# Login\n',
      'docs/prds/features/f01_login/us01_email_login/USER_STORY.md':
          '# Email login\n',
      'docs/prds/features/f01_login/us01_email_login/fr01_validate_credentials.md':
          '# Validate credentials\n',
      recordPath:
          "---\nstatuses:\n  - 'email_login:implemented'\n---\n\n"
          '# Login implementation\n\n## Verification matrix\n\n'
          '- email_login/validate_credentials E01: `rejects a wrong key`\n'
          '- email_login/validate_credentials E02: `rejects an empty key`\n',
    });

    test('prints the folded records under the json matrixRows key', () async {
      final root = await foldRoot();
      final before = _bytesUnder(root);
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['migrate', '--dry-run', '--json']), 0);

      final object = jsonDecode(out.toString()) as Map<String, Object?>;
      expect(object['matrixRows'], {
        'folded': [recordPath],
      });
      expect(
        object['plan'],
        contains('  matrix rows: 2 rows folded into 1 rows in 1 records\n'),
      );
      expect(_bytesUnder(root), before);
    });

    test('with every pin equal the first migrate folds and the rerun has '
        'nothing to migrate', () async {
      final root = await foldRoot();
      final hash = await _dryRunPlanHash(root);
      final applied = writeRunner(root);
      expect(
        await applied.runner.run(['migrate', '--yes', '--plan', hash]),
        0,
        reason: applied.err.toString(),
      );
      expect(
        File('${root.path}/$recordPath').readAsStringSync(),
        contains('$foldedRow\n'),
      );

      final (:runner, :out, :err) = writeRunner(root);
      expect(await runner.run(['migrate', '--dry-run']), 0);

      expect(out.toString(), 'nothing to migrate\n');
    });

    test('the apply writes the folded row and no per-edge-case row', () async {
      final root = await foldRoot();
      final hash = await _dryRunPlanHash(root);
      final applied = writeRunner(root);
      expect(
        await applied.runner.run(['migrate', '--yes', '--plan', hash]),
        0,
        reason: applied.err.toString(),
      );
      final written = File('${root.path}/$recordPath').readAsStringSync();
      expect(written, contains('$foldedRow\n'));
      expect(written, isNot(contains(' E01:')));
    });
  }, skip: hasGit ? null : 'git is not available');
}

final PackVersion _floor = PackFloors.shipped.byPack['prd-core']!;

String _oneMinorBelow(String version) {
  final [major, minor, _] = version.split('.');
  return '$major.${int.parse(minor) - 1}.0';
}
