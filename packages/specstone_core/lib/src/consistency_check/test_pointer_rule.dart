import 'dart:convert';

import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/code_rules.dart'
    show CodePathField, codePathMessageOf, readPathOf;
import 'package:specstone_core/src/consistency_check/exact_case_path.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/consistency_check/models/record_doc.dart';
import 'package:specstone_core/src/consistency_check/models/yaml_entry.dart';
import 'package:specstone_core/src/consistency_check/record_doc.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/record_entries.dart';
import 'package:specstone_core/src/templates/code_link_entry.dart';
import 'package:specstone_core/src/templates/code_target.dart';

/// Returns the test pointer findings of a record [doc]; any other doc has
/// none.
///
/// A line `path[:name]` is resolved from the code root of the record's own
/// target when its item is neither `planned` nor `skipped`. A line naming no
/// item is reported by the record entry rule, never here. A test file is read
/// only to find a name, and at most once per run.
Iterable<Finding> checkTestPointers(
  CheckContext context,
  IndexedDoc doc,
) sync* {
  final read = recordDocOf(context, doc);
  if (read == null) return;
  final RecordDoc(:type, :feature, :lines) = read;
  final fieldId = recordTestFieldOf(type)?.id;
  final target = context.targets
      .where((target) => target.name == doc.target)
      .firstOrNull;
  if (fieldId == null || target == null) return;
  final items = recordItemsOf(feature, context.index.childrenOf);
  for (final YamlEntry(:value, :line) in lines.entriesOf(fieldId)) {
    if (value is! String) continue;
    final parsed = recordCodeLineOf(value);
    final item = items[parsed?.item];
    if (parsed == null || item == null) continue;
    if (!context.index.itemStatus(item, codeTarget: doc.target).isBuilt) {
      continue;
    }
    yield* _resolve(context, doc, target, parsed.code, line);
  }
}

Iterable<Finding> _resolve(
  CheckContext context,
  IndexedDoc doc,
  CodeTarget target,
  String code,
  int line,
) sync* {
  final pointer = CodePointer(code);
  final path = pointer.path;
  final verdict = context.exactPaths.resolve(context.codeRootOf(target), path);
  String shown(String path) => context.projectPathOfCode(target, path);
  if (verdict.kind != CodePathKind.file) {
    yield context.finding(
      doc,
      FindingKind.testsUnresolved,
      line: line,
      message: _unresolvedMessageOf(path, verdict, shown),
      keys: {
        'entry': code,
        if (shown(path) != path) 'codePath': shown(path),
        if (verdict.kind == CodePathKind.wrongCase && verdict.diskPath != null)
          'diskPath': shown(verdict.diskPath!),
      },
    );
    return;
  }
  final name = pointer.tail;
  if (name == null) return;
  if (pointer.fault == CodePointerFault.emptyTail) {
    yield context.finding(
      doc,
      FindingKind.testsUnresolved,
      line: line,
      message: 'the test name after : is empty',
      keys: {'entry': code},
    );
    return;
  }
  final text = testFileTextOf(
    context,
    target,
    readPathOf(path, verdict.diskPath!),
  );
  if (text == null || text.contains(name)) return;
  yield context.finding(
    doc,
    FindingKind.testsUnresolved,
    line: line,
    message: '$name occurs nowhere in ${shown(path)}',
    keys: {
      'entry': code,
      if (shown(path) != path) 'codePath': shown(path),
      'test': name,
    },
  );
}

String _unresolvedMessageOf(
  String path,
  CodePathVerdict verdict,
  String Function(String path) shown,
) => switch (verdict.kind) {
  CodePathKind.parentSegment || CodePathKind.wrongCase => codePathMessageOf(
    CodePathField.implements,
    path,
    verdict,
    shown: shown,
  ),
  _ => path.isEmpty ? 'the test path is empty' : '${shown(path)} is no file',
};

/// Returns the text of the test file at [path] under [target]'s code root, or
/// null when it cannot be read.
///
/// A run reads each file once whichever rule asks first, and an unreadable
/// file adds one warning.
String? testFileTextOf(CheckContext context, CodeTarget target, String path) =>
    (_textsByContext[context] ??= _TestTexts()).textOf(context, target, path);

/// The test files each run has read, held for the run's lifetime.
final Expando<_TestTexts> _textsByContext = Expando('test files read');

/// The text of each test file one run has read, each read once.
final class _TestTexts {
  final Map<(CodeTarget, String), String?> _texts = {};

  /// Returns the text of the file at [path] under [target]'s code root, or
  /// null when it cannot be read; the unreadable file adds one warning.
  String? textOf(CheckContext context, CodeTarget target, String path) {
    final key = (target, path);
    if (_texts.containsKey(key)) return _texts[key];
    final bytes = context.readCodeBytes(target, path);
    String? text;
    if (bytes == null) {
      context.warn(
        '${context.projectPathOfCode(target, path)}: cannot read the file; '
        'tests names in it are not checked',
      );
    } else {
      text = const Utf8Decoder(allowMalformed: true).convert(bytes);
    }
    return _texts[key] = text;
  }
}
