@Tags(['integration'])
library;

import 'dart:async';
import 'dart:io';

import 'package:specstone_core/src/consistency_check/mermaid_node_run.dart';
import 'package:test/test.dart';

import '../../helpers/cold_node.dart';

const _blocks = [
  PendingBlock(hash: 'h0', text: 'sequenceDiagram\n  A->>B: ok'),
  PendingBlock(hash: 'h1', text: 'sequenceDiagram\n  A->>B: x;y'),
];

const _shortDefault = Duration(milliseconds: 400);

const _twoResultLines = '''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.writeln(
    '{"i":1,"diagram":"sequence","parses":false,"message":"boom","line":2}',
  );
''';

void main() {
  late Directory temp;
  var fakeCount = 0;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('mermaid_node_run_test');
  });

  tearDown(() {
    temp.deleteSync(recursive: true);
  });

  /// A start function that runs a Dart script holding [body] as `main`.
  Future<Process> Function(List<String>) fake(String body) {
    final script = File.fromUri(temp.uri.resolve('fake_${fakeCount++}.dart'))
      ..writeAsStringSync(
        "import 'dart:io';\n\nFuture<void> main() async {\n"
        '$body\n  await stdout.flush();\n}\n',
      );
    return (_) => Process.start(Platform.resolvedExecutable, [script.path]);
  }

  test(
    'a missing executable gives no answers and the not-found reason',
    () async {
      final outcome = await MermaidNodeRun(
        start: (_) => throw const ProcessException('node', [], 'none', 2),
      ).parse(_blocks);

      expect(outcome.answered, isEmpty);
      expect(outcome.skipReason, 'node not found');
    },
  );

  test('a hang keeps the answered blocks, marks the run timed out after its '
      'budget, and kills the child', () async {
    final beat = File.fromUri(temp.uri.resolve('beat.txt'))..createSync();
    final outcome = await MermaidNodeRun(
      start: fake("""
$_twoResultLines
  await stdout.flush();
  final beat = File(r'${beat.path}');
  while (true) {
    beat.writeAsStringSync('x', mode: FileMode.append, flush: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
"""),
      timeout: const Duration(seconds: 5),
    ).parse(_blocks);

    expect(outcome.timedOutAfter, const Duration(seconds: 5));
    expect(outcome.skipReason, isNull);
    expect(outcome.answered.keys, ['h0', 'h1']);
    expect(outcome.answered['h0']!.parses, isTrue);
    expect(outcome.answered['h0']!.diagram, 'sequence');
    expect(outcome.answered['h1']!.parses, isFalse);
    expect(outcome.answered['h1']!.message, 'boom');
    expect(outcome.answered['h1']!.blockLine, 2);
    expect(outcome.answered['h1']!.blockHash, 'h1');
    final sizeAtReturn = beat.lengthSync();
    expect(
      sizeAtReturn,
      greaterThan(0),
      reason: 'the child beat before the cut',
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(beat.lengthSync(), sizeAtReturn);
  });

  test('the shipped default timeout is 10 s', () {
    expect(MermaidNodeRun.defaultTimeout, const Duration(seconds: 10));
  });

  test('a runner built with no timeout cuts a hang at the default '
      'timeout', () async {
    final shipped = MermaidNodeRun.defaultTimeout;
    MermaidNodeRun.defaultTimeout = _shortDefault;
    addTearDown(() => MermaidNodeRun.defaultTimeout = shipped);
    final stopwatch = Stopwatch()..start();

    final outcome = await MermaidNodeRun(
      start: fake('  await Future<void>.delayed(const Duration(minutes: 5));'),
    ).parse(_blocks);
    stopwatch.stop();

    expect(outcome.timedOutAfter, _shortDefault);
    expect(
      stopwatch.elapsed,
      greaterThanOrEqualTo(const Duration(milliseconds: 350)),
    );
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('a hang mid-line drops the cut line and keeps the whole ones', () async {
    final outcome = await MermaidNodeRun(
      start: fake('''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.write('{"i":1,"diagr');
  await stdout.flush();
  await Future<void>.delayed(const Duration(minutes: 5));
'''),
      timeout: const Duration(seconds: 5),
    ).parse(_blocks);

    expect(outcome.timedOutAfter, const Duration(seconds: 5));
    expect(outcome.answered.keys, ['h0']);
  });

  test(
    'a non-zero exit drops every answer and names status and stderr',
    () async {
      final outcome = await MermaidNodeRun(
        start: fake('''
$_twoResultLines
  stderr.writeln('first problem');
  stderr.writeln('second problem');
  exit(1);
'''),
      ).parse(_blocks);

      expect(outcome.answered, isEmpty);
      expect(outcome.skipReason, 'node exited with status 1: first problem');
    },
  );

  test('a non-zero exit with no stderr names the status only', () async {
    final outcome = await MermaidNodeRun(start: fake('  exit(3);'))
        .parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node exited with status 3');
  });

  test('a non-JSON line drops every answer and gives a reason', () async {
    final outcome = await MermaidNodeRun(
      start: fake('''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.writeln('not json');
'''),
    ).parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node wrote output that is not a parse result');
  });

  test('a result line for an unknown block drops every answer', () async {
    final outcome = await MermaidNodeRun(
      start: fake('''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.writeln('{"i":7,"diagram":"sequence","parses":true}');
'''),
    ).parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node wrote output that is not a parse result');
  });

  test('a clean exit with a block unanswered drops every answer', () async {
    final outcome = await MermaidNodeRun(
      start: fake(
        '''  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');''',
      ),
    ).parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node wrote output that is not a parse result');
  });

  test('a child that exits before reading stdin throws nothing', () async {
    for (final body in ['  exit(1);', '']) {
      final outcome = await MermaidNodeRun(start: fake(body)).parse(_blocks);

      expect(outcome.answered, isEmpty, reason: 'body: "$body"');
      expect(outcome.skipReason, isNotNull, reason: 'body: "$body"');
    }
  });

  test('blocks sharing a hash go in once and both resolve', () async {
    final outcome =
        await MermaidNodeRun(
          start: fake(
            '''  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');''',
          ),
        ).parse(const [
          PendingBlock(hash: 'same', text: 'sequenceDiagram\n  A->>B: ok'),
          PendingBlock(hash: 'same', text: 'sequenceDiagram\n  A->>B: ok'),
        ]);

    expect(outcome.skipReason, isNull);
    expect(outcome.answered.keys, ['same']);
  });

  test('begin returns while the child parses, its stdin fed before it '
      'answers, and the outcome is the one parse gives', () async {
    final release = File.fromUri(temp.uri.resolve('release.txt'));
    final running = await MermaidNodeRun(
      start: fake("""
  await stdin.drain<void>();
  while (!File(r'${release.path}').existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
$_twoResultLines
"""),
    ).begin(_blocks);

    var answered = false;
    unawaited(running.finish().then((_) => answered = true));
    await running.fed;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(answered, isFalse);

    release.createSync();
    final outcome = await running.finish();
    expect(outcome.skipReason, isNull);
    expect(outcome.answered.keys, ['h0', 'h1']);
  });

  test('the timeout counts from finish, so a child held past it before '
      'finish still answers', () async {
    const timeout = Duration(seconds: 3);
    final release = File.fromUri(temp.uri.resolve('late_release.txt'));
    final running = await MermaidNodeRun(
      start: fake("""
  await stdin.drain<void>();
  while (!File(r'${release.path}').existsSync()) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
$_twoResultLines
"""),
      timeout: timeout,
    ).begin(_blocks);

    await running.fed;
    await Future<void>.delayed(timeout + const Duration(milliseconds: 500));
    release.createSync();
    final outcome = await running.finish();

    expect(outcome.skipReason, isNull);
    expect(outcome.answered.keys, ['h0', 'h1']);
  });

  test('a child that never reads stdin ends at the deadline with the run '
      'marked timed out and no live child', () async {
    final script = fake(
      '  await Future<void>.delayed(const Duration(minutes: 1));',
    );
    late Process child;
    final running = await MermaidNodeRun(
      start: (arguments) async => child = await script(arguments),
      timeout: const Duration(seconds: 2),
    ).begin(_blocks);

    await running.fed.timeout(
      const Duration(seconds: 15),
      onTimeout: () => fail('the feed never ended'),
    );
    final outcome = await running.finish();

    expect(outcome.timedOutAfter, const Duration(seconds: 2));
    await child.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () => fail('the child still runs'),
    );
  });

  test('a feed that throws something other than an IOException ends fed with '
      'that error', () async {
    final running = await MermaidNodeRun(
      start: (_) async => _BrokenStdinProcess(),
    ).begin(_blocks);

    await expectLater(running.fed, throwsStateError);
  });

  test('cancel kills the child', () async {
    final pidFile = File.fromUri(temp.uri.resolve('pid.txt'));
    final running = await MermaidNodeRun(
      start: fake("""
  File(r'${pidFile.path}').writeAsStringSync('\$pid');
  await stdin.drain<void>();
  await Future<void>.delayed(const Duration(minutes: 1));
"""),
    ).begin(_blocks);
    while (!pidFile.existsSync() || pidFile.readAsStringSync().trim().isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final pid = int.parse(pidFile.readAsStringSync().trim());
    expect(Process.killPid(pid, ProcessSignal.sigcont), isTrue);

    await running.cancel();

    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (Process.killPid(pid, ProcessSignal.sigcont)) {
      if (DateTime.now().isAfter(deadline)) fail('the child still runs');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });

  test('no block starts no process and gives no reason', () async {
    var starts = 0;
    final outcome = await MermaidNodeRun(
      start: (_) {
        starts++;
        throw const ProcessException('node', []);
      },
    ).parse(const []);

    expect(starts, 0);
    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, isNull);
  });

  test(
    'another start failure gives a one-line failed-to-start reason',
    () async {
      final outcome = await MermaidNodeRun(
        start: (_) => throw const ProcessException(
          'node',
          [],
          'permission\n  denied\n',
          13,
        ),
      ).parse(_blocks);

      expect(outcome.answered, isEmpty);
      expect(outcome.skipReason, 'node failed to start: permission denied');
    },
  );

  test('invalid UTF-8 on stdout drops every answer', () async {
    final outcome = await MermaidNodeRun(
      start: fake('''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.add([0xff, 0xfe, 0x0a]);
'''),
    ).parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node wrote output that is not a parse result');
  });

  test('a line whose parses is not a bool drops every answer', () async {
    final outcome = await MermaidNodeRun(
      start: fake('''
  stdout.writeln('{"i":0,"diagram":"sequence","parses":true}');
  stdout.writeln('{"i":1,"diagram":"sequence","parses":"yes"}');
'''),
    ).parse(_blocks);

    expect(outcome.answered, isEmpty);
    expect(outcome.skipReason, 'node wrote output that is not a parse result');
  });

  test('real node answers one good and one bad block with no reason', () async {
    await warmNode();
    final outcome = await MermaidNodeRun(timeout: coldHostNodeTimeout)
        .parse(_blocks);

    expect(outcome.skipReason, isNull);
    expect(outcome.answered['h0']!.parses, isTrue);
    expect(outcome.answered['h0']!.diagram, 'sequence');
    expect(outcome.answered['h1']!.parses, isFalse);
    expect(outcome.answered['h1']!.blockLine, 2);
    expect(outcome.answered['h1']!.message, isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 60)));
}

/// A child whose stdin throws a [StateError] on the first write.
final class _BrokenStdinProcess implements Process {
  final _exit = Completer<int>();

  @override
  IOSink get stdin => _BrokenSink();

  @override
  Stream<List<int>> get stdout => const Stream.empty();

  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  Future<int> get exitCode => _exit.future;

  @override
  int get pid => 0;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    if (!_exit.isCompleted) _exit.complete(-9);
    return true;
  }
}

final class _BrokenSink implements IOSink {
  @override
  void write(Object? object) => throw StateError('broken stdin');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
