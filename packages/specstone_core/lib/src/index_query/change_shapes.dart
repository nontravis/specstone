import 'dart:convert';
import 'dart:io';

import 'package:specstone_core/src/index_query/code_root_files.dart'
    show isEmptyCodeEntry, normalCodeEntry;
import 'package:specstone_core/src/index_query/read_answer.dart'
    show fitsNamingLine;
import 'package:yaml/yaml.dart';

/// The project-root path of the change shapes file.
const changeShapesPath = '.specstone/change_shapes.yaml';

const _shapesKey = 'shapes';
const _nameKey = 'name';
const _whenKey = 'when';
const _touchesKey = 'touches';
const _pathKey = 'path';
const _doKey = 'do';

/// One step a change shape asks for: a project-root [path] and what to [doing].
final class ShapeTouch {
  const new({required this.path, required this.doing, required this.line});

  /// The path relative to the project root; may hold a `<word>` segment.
  final String path;

  /// The `do` value.
  final String doing;

  /// The 1-based line of the entry.
  final int line;
}

/// One well-formed shape of `.specstone/change_shapes.yaml`.
final class ChangeShape {
  const new({
    required this.name,
    required this.when,
    required this.touches,
    required this.line,
    required this.whenLines,
    required this.source,
  });

  final String name;

  /// The path prefixes that make the shape fit.
  final List<String> when;

  final List<ShapeTouch> touches;

  /// The 1-based line of the shape's list item.
  final int line;

  /// The 1-based line of each [when] entry, in the same order.
  final List<int> whenLines;

  /// The shape in the file's form, rendered from the values read: a 2-space
  /// list item, its `when` and `touches` as block lists.
  final String source;
}

/// A key a shape, or the file, lacks or holds in the wrong form.
final class ShapeProblem {
  const new({required this.shape, required this.key, required this.line});

  /// The shape's name, or `shapes[<index>]` when unnamed; null for the file.
  final String? shape;

  final String key;

  /// The 1-based line the problem sits on.
  final int line;
}

/// What a read of the change shapes file found.
final class ChangeShapes {
  const new({required this.shapes, required this.problems});

  /// The well-formed shapes, in file order.
  final List<ChangeShape> shapes;

  final List<ShapeProblem> problems;

  /// Reads the file under [projectRoot]; an absent file reads as empty.
  ///
  /// Problems are collected, never thrown, so a caller can print the shapes
  /// that read whole and name the rest.
  static ChangeShapes read(Directory projectRoot) {
    final file = File('${projectRoot.path}/$changeShapesPath');
    if (!file.existsSync()) return const ChangeShapes(shapes: [], problems: []);
    final YamlNode root;
    try {
      root = loadYamlNode(file.readAsStringSync());
    } on YamlException catch (e) {
      return _fileProblem(e.span?.start.line ?? 0);
    } on FormatException {
      return _fileProblem(0);
    } on FileSystemException {
      return _fileProblem(0);
    }
    final shapes = root is YamlMap ? root.nodes[_shapesKey] : null;
    if (shapes is! YamlList) return _fileProblem(root.span.start.line);
    return _ShapeReader().read(shapes);
  }

  static ChangeShapes _fileProblem(int zeroBasedLine) => ChangeShapes(
    shapes: const [],
    problems: [
      ShapeProblem(shape: null, key: _shapesKey, line: zeroBasedLine + 1),
    ],
  );
}

final class _ShapeReader {
  final shapes = <ChangeShape>[];
  final _names = <String>{};
  final problems = <ShapeProblem>[];

  ChangeShapes read(YamlList list) {
    for (final (index, node) in list.nodes.indexed) {
      _readShape(index, node);
    }
    return ChangeShapes(shapes: shapes, problems: problems);
  }

  void _readShape(int index, YamlNode node) {
    final fields = node is YamlMap ? node : null;
    final line = node.span.start.line + 1;
    final nameNode = fields?.nodes[_nameKey];
    final named = nameNode is YamlScalar ? nameNode.value : null;
    final name = named is String && _isHeaderSafe(named) ? named : null;
    final isRepeat = name != null && !_names.add(name);
    final label = name ?? 'shapes[$index]';
    final before = problems.length;

    void problem(String key, [int? at]) =>
        problems.add(ShapeProblem(shape: label, key: key, line: at ?? line));
    if (name == null || isRepeat) {
      problem(_nameKey, nameNode == null ? null : _lineOf(nameNode));
    }

    final when = _readWhen(fields?.nodes[_whenKey], problem);
    final touches = _readTouches(fields?.nodes[_touchesKey], problem);
    if (problems.length > before || name == null) return;
    shapes.add(
      ChangeShape(
        name: name,
        when: [for (final (value, _) in when) value],
        touches: touches,
        line: line,
        whenLines: [for (final (_, at) in when) at],
        source: _render(name, when, touches),
      ),
    );
  }

  List<(String, int)> _readWhen(
    YamlNode? node,
    void Function(String key, [int? at]) problem,
  ) {
    if (node == null) {
      problem(_whenKey);
      return const [];
    }
    if (node is! YamlList || node.isEmpty) {
      problem(_whenKey, _lineOf(node));
      return const [];
    }
    final values = <(String, int)>[];
    for (final entry in node.nodes) {
      final value = entry is YamlScalar ? entry.value : null;
      if (value is String && !isEmptyCodeEntry(value)) {
        values.add((value, _lineOf(entry)));
      } else {
        problem(_whenKey, _lineOf(entry));
      }
    }
    return values;
  }

  List<ShapeTouch> _readTouches(
    YamlNode? node,
    void Function(String key, [int? at]) problem,
  ) {
    if (node == null) {
      problem(_touchesKey);
      return const [];
    }
    if (node is! YamlList || node.isEmpty) {
      problem(_touchesKey, _lineOf(node));
      return const [];
    }
    final touches = <ShapeTouch>[];
    for (final entry in node.nodes) {
      final line = _lineOf(entry);
      final fields = entry is YamlMap ? entry : null;
      final path = _pathOf(fields?.nodes[_pathKey]);
      final doing = _stringOf(fields?.nodes[_doKey]);
      if (path == null) problem(_pathKey, line);
      if (doing == null) problem(_doKey, line);
      if (path != null && doing != null) {
        touches.add(ShapeTouch(path: path, doing: doing, line: line));
      }
    }
    return touches;
  }

  String? _stringOf(YamlNode? node) {
    final value = node is YamlScalar ? node.value : null;
    return value is String ? value : null;
  }

  /// A `path` that names something: not empty, and not the project root alone.
  String? _pathOf(YamlNode? node) {
    final value = _stringOf(node);
    return value == null || isEmptyCodeEntry(value) ? null : value;
  }

  /// The shape in D1's form, written from the values so a flow-style file, a
  /// comment, or an alias prints as the values it holds.
  String _render(
    String name,
    List<(String, int)> when,
    List<ShapeTouch> touches,
  ) {
    final out = StringBuffer('  - name: ${_scalarOf(name)}\n    when:\n');
    for (final (value, _) in when) {
      out.write('      - ${_scalarOf(value)}\n');
    }
    out.write('    touches:\n');
    for (final touch in touches) {
      out.write(
        '      - path: ${_scalarOf(touch.path)}\n'
        '        do: ${_scalarOf(touch.doing)}\n',
      );
    }
    return out.toString();
  }
}

/// Whether [name] fits the `==> change shape: <name> <==` header: one
/// non-blank line that holds no ` <==`.
bool _isHeaderSafe(String name) =>
    name.trim().isNotEmpty && fitsNamingLine(name);

/// Returns [value] as a YAML scalar that reads back as the same string: plain
/// when it does, else double-quoted.
String _scalarOf(String value) =>
    _readsBackPlain(value) ? value : jsonEncode(value);

bool _readsBackPlain(String value) {
  try {
    return loadYaml(value) == value;
  } on YamlException {
    return false;
  }
}

int _lineOf(YamlNode node) => node.span.start.line + 1;

/// Returns the blocks of the shapes of [shapes] that fit one of
/// [projectPaths], in file order, each once, or '' when none fits.
///
/// A shape fits when some `when` prefix starts some path by whole segment. A
/// block is its `==> change shape: <name> <==` line, the shape rendered from
/// its values, and a blank line.
String changeShapeBlocks(ChangeShapes shapes, Set<String> projectPaths) {
  final paths = [for (final path in projectPaths) _segmentsOf(path)];
  return [
    for (final shape in shapes.shapes)
      if (shape.when.any((prefix) => _fitsAny(_segmentsOf(prefix), paths)))
        '==> change shape: ${shape.name} <==\n${shape.source}\n',
  ].join();
}

final _placeholderSegment = RegExp(r'^<[^/<>]+>$');

List<String> _segmentsOf(String path) {
  final normal = normalCodeEntry(path);
  return normal.isEmpty ? const [] : normal.split('/');
}

bool _fitsAny(List<String> prefix, List<List<String>> paths) =>
    prefix.isNotEmpty && paths.any((path) => _startsWith(path, prefix));

bool _startsWith(List<String> path, List<String> prefix) {
  if (prefix.length > path.length) return false;
  for (final (at, segment) in prefix.indexed) {
    if (segment != path[at] && !_placeholderSegment.hasMatch(segment)) {
      return false;
    }
  }
  return true;
}
