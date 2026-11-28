import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/setup_migration/host_render.dart';
import 'package:specstone_core/src/templates/project_config.dart'
    show ProjectConfig;
import 'package:specstone_core/src/templates/shipped_pack_files.dart'
    show shippedPackVersions;
import 'package:test/test.dart';

import '../../../../specstone_core/test/helpers/shipped_pins.dart';
import '../../../../specstone_core/test/helpers/skill_files.dart';
import '../../../../specstone_core/test/helpers/temp_tree.dart';
import '../../../../specstone_core/test/helpers/write_fixture.dart'
    show testHome;
import '../../helpers/write_runner.dart';

/// The config line `init` prints, then the Codex trust line that follows it.
String _closingLines() {
  final versions = shippedPackVersions();
  return 'created .specstone/config.yaml: '
      'prd-core ${versions['prd-core']}, '
      'software-tech ${versions['software-tech']}\n'
      'trust the Specstone hook in Codex: open /hooks in a trusted project\n';
}

void main() {
  test('list --draft lists every doc init created', () async {
    final root = await writeTree({'keep.txt': 'x\n'});
    final (:runner, :out, :err) = writeRunner(root);
    await runner.run(['init']);
    expect(out.toString(), endsWith(_closingLines()));

    final listed = writeRunner(root);
    final listRunner = listed.runner;
    final listOut = listed.out;
    final listErr = listed.err;
    const fixedTitles = {
      'project': 'Project context',
      'goal': 'Project goals',
      'glossary': 'Domain glossary',
      'features': 'Feature map',
      'gnfr': 'Project-wide non-functional requirements',
      'tech_stack': 'Tech stack',
    };
    for (final MapEntry(key: type, value: title) in fixedTitles.entries) {
      expect(await listRunner.run(['list', type, '--draft']), 0, reason: type);
      expect(listOut.toString(), contains('$type ($type) — $title · draft · '));
      listOut.clear();
    }
    expect(listErr.toString(), isEmpty);
  });

  test('init prints '
      'the agent files before the config line', () async {
    final root = await writeTree({'CLAUDE.md': "Owner's rules\n"});
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['init']), 0);

    expect(
      out.toString(),
      endsWith(
        'created .specstone/AGENT.md\n'
        'updated CLAUDE.md\n'
        '${skillCountLines().join('\n')}\n'
        '${_closingLines()}',
      ),
    );
    for (final file in renderHostFiles()) {
      expect(
        File('${root.path}/${file.path}').readAsStringSync(),
        file.text,
        reason: file.path,
      );
    }
  });

  test('init prints created for a new settings file and updated for an '
      'existing one', () async {
    final fresh = await writeTree({'keep.txt': 'x\n'});
    final existing = await writeTree({'.claude/settings.json': '{}\n'});
    final first = writeRunner(fresh);
    final second = writeRunner(existing);

    expect(await first.runner.run(['init']), 0);
    expect(await second.runner.run(['init']), 0);

    expect(first.out.toString(), contains('\ncreated .claude/settings.json\n'));
    expect(
      second.out.toString(),
      contains('\nupdated .claude/settings.json\n'),
    );
    expect(first.err.toString(), isEmpty);
  });

  test(
    'init refuses a malformed settings file, exit 65, writing nothing',
    () async {
      final root = await writeTree({'.claude/settings.json': '{ not json'});
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init']), 65);

      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('.claude/settings.json'));
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
      expect(
        File('${root.path}/.claude/settings.json').readAsStringSync(),
        '{ not json',
      );
    },
  );

  test('init prints no old plugin line, even with the plugin on', () async {
    final root = await writeTree({
      '.claude/settings.json':
          '{"enabledPlugins": {"specstone@specstone": true}}',
    });
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['init']), 0);

    expect(err.toString(), isEmpty);
  });

  test(
    'init on a CLAUDE.md with an unclosed Specstone block '
    'refuses a malformed instruction file, exit 65, writing nothing',
    () async {
      final root = await writeTree({
        'CLAUDE.md': '<!-- BEGIN specstone v1.0.0 -->\nno end\n',
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init']), 65);

      expect(out.toString(), isEmpty);
      expect(err.toString(), startsWith('CLAUDE.md:1: '));
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
      expect(Directory('${root.path}/docs').existsSync(), isFalse);
    },
  );

  test('init in a configured folder prints the config_exists '
      'line', () async {
    final root = await writeTree({
      '.specstone/config.yaml': shippedPinsConfig(),
    });
    final (:runner, :out, :err) = writeRunner(root);

    final status = await runner.run(['init']);

    expect(status, 64);
    expect(out.toString(), isEmpty);
    expect(
      err.toString(),
      '.specstone/config.yaml: this folder is already a Specstone project; '
      'run specstone migrate to upgrade its packs\n',
    );
  });

  test(
    'init --yes --plan is a usage error, exit 64, and writes nothing',
    () async {
      final root = await writeTree({'keep.txt': 'x\n'});
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--yes', '--plan', '000000000000']), 64);
      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('"--yes"'));
      expect(err.toString(), contains('Usage: specstone init'));
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
    },
  );

  test('init --pack marketing in an empty folder pins prd-core and marketing '
      'only', () async {
    final root = await writeTree({'keep.txt': 'x\n'});
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['init', '--pack', 'marketing']), 0);

    final versions = shippedPackVersions();
    expect(
      File('${root.path}/.specstone/config.yaml').readAsStringSync(),
      startsWith(
        'packs:\n  prd-core: ${versions['prd-core']}\n'
        '  marketing: ${versions['marketing']}\n',
      ),
    );
    expect(ProjectConfig.read(root).pins.keys, ['prd-core', 'marketing']);
    expect(File('${root.path}/docs/specs/TECH_STACK.md').existsSync(), isFalse);
    expect(err.toString(), isEmpty);
  });

  test(
    'init --pack My_Pack exits 64 and leaves the folder as it was',
    () async {
      final root = await writeTree({'keep.txt': 'x\n'});
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--pack', 'My_Pack']), 64);

      expect(out.toString(), isEmpty);
      expect(err.toString(), contains('Usage: specstone init'));
      expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
      expect(Directory('${root.path}/docs').existsSync(), isFalse);
    },
  );

  test('init --pack nope refuses pack_not_found with exit 78', () async {
    final root = await writeTree({'keep.txt': 'x\n'});
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['init', '--pack', 'nope']), 78);

    expect(out.toString(), isEmpty);
    expect(err.toString(), contains('no shipped or personal pack named nope'));
    expect(Directory('${root.path}/.specstone').existsSync(), isFalse);
  });

  group('init --list-packs', () {
    /// Writes the pack folder [name] holding a manifest to the test home.
    void homePack(String name, String manifest) {
      File('${testHome().path}/.specstone/packs/$name/pack.yaml')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(manifest);
    }

    List<String> shippedLines() {
      final versions = shippedPackVersions();
      return [
        for (final MapEntry(:key, :value) in versions.entries) '$key $value',
      ];
    }

    test('init --list-packs prints the pack list and leaves the folder as it '
        'was', () async {
      final root = await writeTree({});
      homePack('acme', 'name: acme\nversion: 1.2.0\n');
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--list-packs']), 0);

      expect(
        out.toString().trimRight().split('\n'),
        [...shippedLines(), 'acme 1.2.0 (personal)']..sort(),
      );
      expect(err.toString(), isEmpty);
      expect(root.listSync(), isEmpty);
    });

    test('init --list-packs --json prints the packs object with an empty '
        'warnings array', () async {
      final root = await writeTree({});
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--list-packs', '--json']), 0);

      final json = jsonDecode(out.toString()) as Map<String, Object?>;
      final versions = shippedPackVersions();
      expect(json['warnings'], isEmpty);
      expect(json['packs'], [
        for (final MapEntry(:key, :value) in versions.entries)
          {'name': key, 'version': value, 'personal': false},
      ]);
      expect(err.toString(), isEmpty);
    });

    test('init --list-packs in a configured folder prints the list and no '
        'config_exists', () async {
      final root = await writeTree({
        '.specstone/config.yaml': shippedPinsConfig(),
      });
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--list-packs']), 0);

      expect(out.toString(), contains('prd-core '));
      expect(err.toString(), isEmpty);
    });

    test('a broken personal pack prints one warning on stderr and is absent '
        'from the list', () async {
      final root = await writeTree({});
      homePack('broken', 'name: broken\nversion: 1.0\n');
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--list-packs']), 0);

      expect(out.toString(), isNot(contains('broken')));
      final lines = err.toString().trimRight().split('\n');
      expect(lines, hasLength(1));
      expect(lines.single, startsWith('⚠️ WARNING: '));
      expect(lines.single, contains('broken'));
    });

    test('init --list-packs leaves out a home folder whose name --pack '
        'refuses, in text and in --json', () async {
      final root = await writeTree({});
      homePack('My_Pack', 'name: My_Pack\nversion: 1.0.0\n');
      final text = writeRunner(root);
      final asJson = writeRunner(root);

      expect(await text.runner.run(['init', '--list-packs']), 0);
      expect(await asJson.runner.run(['init', '--list-packs', '--json']), 0);

      expect(text.out.toString(), isNot(contains('My_Pack')));
      expect(asJson.out.toString(), isNot(contains('My_Pack')));
      expect(text.err.toString(), isEmpty);
    });

    test('init --list-packs --json with a broken personal pack names it in '
        'warnings only', () async {
      final root = await writeTree({});
      homePack('broken', 'name: broken\nversion: 1.0\n');
      final (:runner, :out, :err) = writeRunner(root);

      expect(await runner.run(['init', '--list-packs', '--json']), 0);

      final json = jsonDecode(out.toString()) as Map<String, Object?>;
      expect(json['warnings'], hasLength(1));
      expect((json['warnings']! as List).single, contains('broken'));
      expect([
        for (final pack in json['packs']! as List) (pack as Map)['name'],
      ], isNot(contains('broken')));
      expect(err.toString(), isEmpty);
    });

    test(
      'init --list-packs with --pack, and init --json alone, exit 64',
      () async {
        for (final args in [
          ['init', '--list-packs', '--pack', 'marketing'],
          ['init', '--json'],
        ]) {
          final root = await writeTree({});
          final (:runner, :out, :err) = writeRunner(root);

          expect(await runner.run(args), 64, reason: args.join(' '));

          expect(out.toString(), isEmpty, reason: args.join(' '));
          expect(root.listSync(), isEmpty, reason: args.join(' '));
        }
      },
    );
  });

  test('init takes no argument', () async {
    final root = await writeTree({'keep.txt': 'x\n'});
    final (:runner, :out, :err) = writeRunner(root);

    expect(await runner.run(['init', 'extra']), 64);
    expect(out.toString(), isEmpty);
  });
}
