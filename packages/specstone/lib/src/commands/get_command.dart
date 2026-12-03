import 'package:specstone/src/commands/specstone_command.dart';
import 'package:specstone_core/specstone_core.dart';

/// Prints the docs each name addresses, or one section or item of each.
class GetCommand extends SpecstoneCommand {
  new() {
    argParser
      ..addFlag('json', negatable: false, help: 'Print JSON instead of text.')
      ..addFlag(
        'paths',
        negatable: false,
        help: 'Print each start-to-end path of a journey.',
      )
      ..addOption(
        'path',
        valueHelp: 'name',
        help: 'Print one start-to-end path of a journey.',
      )
      ..addFlag(
        'code',
        negatable: false,
        help: 'Print the code each step of a journey reaches.',
      );
    addOutOption();
    addTargetOption();
  }

  @override
  String get name => 'get';

  @override
  String get description =>
      'Print the docs each name addresses, or a section, in one call.';

  @override
  String get invocation =>
      'specstone get <name | path>[#<section key>|#<item ID>] … '
      '[--paths | --path <name> | --code] [--json] [--out [<path>]]';

  @override
  Future<int> run() async {
    final args = argResults!;
    final asJson = args.flag('json');
    final rest = args.rest;
    if (rest.isEmpty) {
      return fail(
        missingArgument('get', 'a name', 'specstone get login'),
        asJson: asJson,
      );
    }
    final paths = args.flag('paths');
    final code = args.flag('code');
    final pathName = args.option('path');
    final conflict = _conflictOf(paths: paths, code: code, path: pathName);
    if (conflict != null) {
      return fail(
        IndexFault(IndexFaultCode.argumentConflict, conflict),
        asJson: asJson,
      );
    }
    final option = paths
        ? '--paths'
        : (code ? '--code' : (pathName == null ? null : '--path'));
    if (option != null && rest.length > 1) {
      return fail(
        IndexFault(
          IndexFaultCode.argumentInvalid,
          '$option takes one name, got ${rest.length}',
        ),
        asJson: asJson,
      );
    }
    return runRead((session) {
      if (option != null &&
          session.index.splitAddress(rest.first).sectionKey != null) {
        throw IndexFault(
          IndexFaultCode.argumentConflict,
          '$option takes no #<section key> or #<item ID>',
        );
      }
      return switch ((paths, code, pathName)) {
        (true, _, _) => answerJourneyPaths(
          session.index,
          rest.first,
          codeTarget: targetOf(args),
        ),
        (_, true, _) => answerJourneyCode(
          session.index,
          rest.first,
          codeTarget: targetOf(args),
        ),
        (_, _, final name?) => answerJourneyPath(
          session.index,
          rest.first,
          name,
          codeTarget: targetOf(args),
        ),
        _ => answerGet(session.index, rest, codeTarget: targetOf(args)),
      };
    }, asJson: asJson);
  }

  static String? _conflictOf({
    required bool paths,
    required bool code,
    required String? path,
  }) {
    if (paths && code) return '--code and --paths cannot be given together';
    if (paths && path != null) {
      return '--path and --paths cannot be given together';
    }
    if (code && path != null) {
      return '--code and --path cannot be given together';
    }
    return null;
  }
}
