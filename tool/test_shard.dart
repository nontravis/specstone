// Prints the test files of one CI shard, split by measured seconds.
//
// Usage: dart run tool/test_shard.dart <core|cli> <shard count> <shard index>
//            [--heaviest-first]
//
// Run from the repo root. `core` is `packages/specstone_core`, `cli` is
// `packages/specstone`. Prints one `*_test.dart` path per line, relative to
// that package, `/`-separated, sorted ascending. `--heaviest-first` prints the
// heaviest file first (ties by path): `dart test` starts files in the order
// given, so a long file then starts early. Weights come from
// `tool/test_timings.json`. Exit 0 on success, 1 (nothing on stdout) on bad
// arguments, a missing or malformed timing file, or a count above the number
// of test files.
import 'dart:convert';
import 'dart:io';

const String _timingsPath = 'tool/test_timings.json';
const String _testSuffix = '_test.dart';
const double _unknownWeight = 1.0;
const String _heaviestFirst = '--heaviest-first';
const Map<String, String> _packages = {
  'core': 'packages/specstone_core',
  'cli': 'packages/specstone',
};

/// A refused run: printed as `test_shard: <message>` on stderr, exit 1.
final class _Failure implements Exception {
  new(this.message);

  final String message;
}

void main(List<String> arguments) {
  try {
    final shard = _split(_Options.parse(arguments));
    stdout.writeln(shard.join('\n'));
  } on _Failure catch (failure) {
    stderr.writeln('test_shard: ${failure.message}');
    exitCode = 1;
  } on FileSystemException catch (error) {
    stderr.writeln('test_shard: ${error.message}: ${error.path}');
    exitCode = 1;
  }
}

/// The three positional arguments and the order flag, checked.
final class _Options {
  const new({
    required this.suite,
    required this.count,
    required this.index,
    required this.isHeaviestFirst,
  });

  factory parse(List<String> arguments) {
    const usage =
        'usage: dart run tool/test_shard.dart '
        '<core|cli> <shard count> <shard index> [$_heaviestFirst]';
    final isHeaviestFirst =
        arguments.length == 4 && arguments.last == _heaviestFirst;
    if (arguments.length != 3 && !isHeaviestFirst) throw _Failure(usage);
    final [suite, countText, indexText, ...] = arguments;
    final count = int.tryParse(countText);
    final index = int.tryParse(indexText);
    if (!_packages.containsKey(suite) || count == null || index == null) {
      throw _Failure(usage);
    }
    if (count < 1) throw _Failure('shard count must be at least 1: $count');
    if (index < 0 || index >= count) {
      throw _Failure('shard index must be in 0..${count - 1}: $index');
    }
    return _Options(
      suite: suite,
      count: count,
      index: index,
      isHeaviestFirst: isHeaviestFirst,
    );
  }

  final String suite;
  final int count;
  final int index;
  final bool isHeaviestFirst;
}

/// Returns the files of shard [options]`.index`, sorted by path, or heaviest
/// first (ties by path) under `--heaviest-first`.
List<String> _split(_Options options) {
  final files = _testFiles(_packages[options.suite]!);
  if (options.count > files.length) {
    throw _Failure(
      'shard count ${options.count} is above the ${files.length} test files '
      'of ${options.suite}',
    );
  }
  final seconds = _readTimings(options.suite);
  final fallback = _medianOfKnown(files, seconds);
  final weights = {for (final file in files) file: seconds[file] ?? fallback};
  final shard = _assign(files, weights, options.count)[options.index]..sort();
  if (!options.isHeaviestFirst) return shard;
  return shard..sort(
    (a, b) => switch (weights[b]!.compareTo(weights[a]!)) {
      0 => a.compareTo(b),
      final order => order,
    },
  );
}

/// Deals [files] into [count] shards: longest first, into the lightest shard
/// (ties: fewer files, then lowest index).
List<List<String>> _assign(
  List<String> files,
  Map<String, double> weights,
  int count,
) {
  final byWeight = [...files]
    ..sort((a, b) {
      final byLoad = weights[b]!.compareTo(weights[a]!);
      return byLoad != 0 ? byLoad : a.compareTo(b);
    });
  final loads = List<double>.filled(count, 0);
  final sizes = List<int>.filled(count, 0);
  final shards = List.generate(count, (_) => <String>[]);
  for (final file in byWeight) {
    var lightest = 0;
    for (var i = 1; i < count; i++) {
      final lighter = loads[i] != loads[lightest]
          ? loads[i] < loads[lightest]
          : sizes[i] < sizes[lightest];
      if (lighter) lightest = i;
    }
    shards[lightest].add(file);
    loads[lightest] += weights[file]!;
    sizes[lightest]++;
  }
  return shards;
}

/// Lists the `*_test.dart` files under `<package>/test`, relative to the
/// package.
List<String> _testFiles(String package) {
  final testFolder = Directory('$package/test');
  if (!testFolder.existsSync()) {
    throw _Failure('no test folder: ${testFolder.path}');
  }
  final prefix = '$package/';
  return [
    for (final entity in testFolder.listSync(recursive: true))
      if (entity is File && entity.path.endsWith(_testSuffix))
        entity.path.replaceAll(r'\', '/').substring(prefix.length),
  ]..sort();
}

Map<String, double> _readTimings(String suite) {
  final file = File(_timingsPath);
  if (!file.existsSync()) throw _Failure('missing timing file: $_timingsPath');
  final Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync());
  } on FormatException catch (error) {
    throw _Failure('malformed timing file $_timingsPath: ${error.message}');
  }
  final entries = decoded is Map<String, Object?> ? decoded[suite] : null;
  if (entries is! Map<String, Object?>) {
    throw _Failure('timing file $_timingsPath has no "$suite" object');
  }
  return {
    for (final MapEntry(:key, :value) in entries.entries)
      key: value is num && value.isFinite && value >= 0
          ? value.toDouble()
          : throw _Failure('timing for $key is not a finite number >= 0'),
  };
}

/// Returns the median of the timings whose file exists, else the default.
double _medianOfKnown(List<String> files, Map<String, double> seconds) {
  final known = [for (final file in files) ?seconds[file]]..sort();
  if (known.isEmpty) return _unknownWeight;
  final middle = known.length ~/ 2;
  return known.length.isOdd
      ? known[middle]
      : (known[middle - 1] + known[middle]) / 2;
}
