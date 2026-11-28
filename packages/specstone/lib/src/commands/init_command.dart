import 'package:specstone/src/commands/specstone_command.dart';
import 'package:specstone_core/specstone_core.dart';

/// Sets up a new project: the config and the singular docs as drafts.
class InitCommand extends SpecstoneCommand {
  new() {
    argParser
      ..addMultiOption(
        'pack',
        valueHelp: 'pack',
        splitCommas: false,
        help:
            'Pin a shipped or personal pack and each pack it extends, with '
            'prd-core; with none, pins prd-core and software-tech.',
      )
      ..addFlag(
        'list-packs',
        negatable: false,
        help: 'Print the packs --pack takes and write nothing.',
      )
      ..addFlag(
        'json',
        negatable: false,
        help: 'With --list-packs: print the list as one JSON object.',
      );
  }

  @override
  String get name => 'init';

  @override
  String get description =>
      'Set up a new project: the config and the singular docs as drafts.';

  @override
  String get invocation =>
      'specstone init [--pack <pack> …] | specstone init --list-packs [--json]';

  @override
  Future<int> run() async {
    final args = argResults!;
    if (args.rest.isNotEmpty) {
      usageException('Expected no argument, got ${args.rest.length}.');
    }
    final packs = args.multiOption('pack');
    final listPacksRun = args.flag('list-packs');
    if (listPacksRun && packs.isNotEmpty) {
      usageException('--list-packs does not go with --pack.');
    }
    if (args.flag('json') && !listPacksRun) {
      usageException('--json goes only with --list-packs.');
    }
    if (!packs.every(isPackName)) {
      usageException('--pack takes a pack name in kebab-case');
    }
    final runner = specstoneRunner;
    if (listPacksRun) return _printPackList(args.flag('json'));
    try {
      return await runInit(
        InitRequest(
          workingDirectory: runner.workingDirectory,
          homeDirectory: runner.homeDirectory,
          templates: runner.templates,
          out: runner.out,
          packs: packs,
        ),
      );
    } on SpecstoneFault catch (fault) {
      return fail(fault, asJson: false);
    }
  }

  /// Prints the packs `--pack` takes as text or one JSON object, exit 0.
  int _printPackList(bool asJson) {
    final runner = specstoneRunner;
    final list = listPacks(
      runner.templates,
      homeDirectory: runner.homeDirectory,
    );
    if (asJson) {
      runner.out.writeln(
        SpecstoneCommand.pretty.convert({
          'packs': [for (final pack in list.packs) pack.toJson()],
          'warnings': list.warnings,
        }),
      );
      return 0;
    }
    warn(list.warnings);
    for (final pack in list.packs) {
      final suffix = pack.isPersonal ? ' (personal)' : '';
      runner.out.writeln('${pack.name} ${pack.version}$suffix');
    }
    return 0;
  }
}
