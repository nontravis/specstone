import 'package:specstone_core/src/fault.dart';
import 'package:specstone_core/src/index_query/index_fault.dart';
import 'package:test/test.dart';

void main() {
  test('the eleven index fault codes in catalog order, with their exits', () {
    expect(
      [for (final c in IndexFaultCode.values) (c.wire, c.exitStatus)],
      [
        ('argument_missing', 64),
        ('argument_conflict', 64),
        ('argument_invalid', 64),
        ('doc_not_found', 64),
        ('section_not_found', 64),
        ('untyped_target', 64),
        ('code_path_not_found', 64),
        ('code_path_outside_project', 64),
        ('query_too_short', 64),
        ('index_not_writable', 73),
        ('index_busy', 75),
      ],
    );
  });

  test('an index fault carries code and message only', () {
    final fault = IndexFault(
      IndexFaultCode.docNotFound,
      'no doc carries the name logn',
    );
    expect(fault.toJson(), {
      'error': {
        'code': 'doc_not_found',
        'message': 'no doc carries the name logn',
      },
    });
    expect(fault.toText(), 'no doc carries the name logn');
  });

  test('only a busy or unwritable index asks for a rerun', () {
    expect(
      {
        for (final code in IndexFaultCode.values)
          code.wire: IndexFault(code, 'x').rerun,
      }.entries.where((entry) => entry.value).map((entry) => entry.key),
      ['index_not_writable', 'index_busy'],
    );
  });

  group('IndexFaults', () {
    final faults = IndexFaults([
      IndexFault(IndexFaultCode.docNotFound, 'no doc carries the name logn'),
      IndexFault(
        IndexFaultCode.sectionNotFound,
        'no doc named login holds a section with the key acceptance',
      ),
    ]);

    test('prints one line per fault, in order', () {
      expect(
        faults.toText(),
        'no doc carries the name logn\n'
        'no doc named login holds a section with the key acceptance',
      );
    });

    test("the envelope and the exit status are the first fault's", () {
      expect(faults.toJson(), {
        'error': {
          'code': 'doc_not_found',
          'message': 'no doc carries the name logn',
        },
      });
      expect(faults.exitStatus, 64);
      expect(
        IndexFaults([
          IndexFault(IndexFaultCode.indexBusy, 'busy'),
          IndexFault(IndexFaultCode.docNotFound, 'x'),
        ]).exitStatus,
        75,
      );
    });

    test('runs its faults commands in order, once each, no rerun', () {
      final runs = IndexFaults([
        IndexFault(
          IndexFaultCode.untypedTarget,
          'notes.md is untyped',
          run: ['specstone get notes.md'],
        ),
        IndexFault(IndexFaultCode.docNotFound, 'no doc carries the name x'),
        IndexFault(
          IndexFaultCode.untypedTarget,
          'notes.md is untyped',
          run: ['specstone get notes.md', 'specstone get other.md'],
        ),
        IndexFault(IndexFaultCode.indexBusy, 'busy'),
      ]);
      expect(runs, isA<RunsCommands>());
      expect(runs.run, ['specstone get notes.md', 'specstone get other.md']);
      expect(runs.rerun, isFalse);
    });
  });
}
