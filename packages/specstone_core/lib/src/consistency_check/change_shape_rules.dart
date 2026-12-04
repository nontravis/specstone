import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/exact_case_path.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/index_query/change_shapes.dart';
import 'package:specstone_core/src/index_query/code_root_files.dart'
    show isOutsideCodeEntry;

const _separator = '/';
const _shapeKey = 'shape';
const _entryKey = 'entry';
const _keyKey = 'key';

/// A `<word>` path segment, which stands for any one name.
final _placeholderSegment = RegExp(r'^<[^/<>]+>$');

/// Returns one `change_shape_invalid` finding per problem `ChangeShapes.read`
/// holds, then one `change_shape_path_missing` per `touches` path and `when`
/// prefix that names no file or folder in exact letter case.
///
/// Each finding sits in the shapes file and carries no `name`. A path with a
/// `<word>` segment is judged up to the folder before that segment.
Iterable<Finding> changeShapeFindings(CheckContext context) sync* {
  final shapes = ChangeShapes.read(context.projectRoot);
  for (final ShapeProblem(:shape, :key, :line) in shapes.problems) {
    yield Finding(
      kind: FindingKind.changeShapeInvalid,
      path: changeShapesPath,
      line: line,
      message: shape == null
          ? 'the file holds no readable shapes list'
          : 'shape "$shape" lacks a usable $key',
      keys: {_shapeKey: ?shape, _keyKey: key},
    );
  }
  final paths = ExactCasePaths();
  for (final shape in shapes.shapes) {
    final entries = [
      for (final (index, prefix) in shape.when.indexed)
        (prefix, shape.whenLines[index]),
      for (final touch in shape.touches) (touch.path, touch.line),
    ];
    for (final (entry, line) in entries) {
      if (_namesSomething(context, paths, entry)) continue;
      yield Finding(
        kind: FindingKind.changeShapePathMissing,
        path: changeShapesPath,
        line: line,
        message: _leavesRoot(entry)
            ? 'shape "${shape.name}" names "$entry", which leaves the project '
                  'root'
            : 'shape "${shape.name}" names "$entry", which does not exist',
        keys: {_shapeKey: shape.name, _entryKey: entry},
      );
    }
  }
}

bool _namesSomething(CheckContext context, ExactCasePaths paths, String entry) {
  final segments = entry.split(_separator);
  final fixed = segments
      .takeWhile((segment) => !_placeholderSegment.hasMatch(segment))
      .toList();
  final verdict = paths.resolve(context.projectRoot, fixed.join(_separator));
  final cutAtPlaceholder = fixed.length < segments.length;
  return verdict.exists ||
      cutAtPlaceholder && verdict.kind == CodePathKind.empty;
}

bool _leavesRoot(String entry) => isOutsideCodeEntry(entry);
