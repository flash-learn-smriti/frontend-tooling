import 'dart:convert';

import 'package:agentctl/src/gates/data/step_test_runner.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const String _kTree = '/scratch/mutation_1/packages/demo';
const String _kFile = 'test/stamp_test.dart';

String _events(List<Map<String, Object?>> events) =>
    events.map(jsonEncode).join('\n');

Map<String, Object?> _suite() => <String, Object?>{
  'type': 'suite',
  'suite': <String, Object?>{'id': 0, 'path': '$_kTree/$_kFile'},
};

Map<String, Object?> _start(int id, String name) => <String, Object?>{
  'type': 'testStart',
  'test': <String, Object?>{'id': id, 'name': name, 'suiteID': 0},
};

Map<String, Object?> _done(int id, String result) => <String, Object?>{
  'type': 'testDone',
  'testID': id,
  'result': result,
};

final ProcResult _kGreen = ProcResult(
  0,
  _events(<Map<String, Object?>>[
    _suite(),
    _start(1, 'stamps now'),
    _done(1, 'success'),
  ]),
  '',
);

final ProcResult _kAssertionFailure = ProcResult(
  1,
  _events(<Map<String, Object?>>[
    _suite(),
    _start(1, 'stamps now'),
    <String, Object?>{
      'type': 'error',
      'testID': 1,
      'error': 'Expected: <2030-05-06>\n  Actual: <2026-01-01>\n',
    },
    _done(1, 'failure'),
  ]),
  '',
);

final ProcResult _kCompileFailure = ProcResult(
  1,
  _events(<Map<String, Object?>>[
    _suite(),
    _start(1, 'loading $_kTree/$_kFile'),
    <String, Object?>{
      'type': 'error',
      'testID': 1,
      'error':
          'Failed to load "$_kFile": lib/stamp.dart:9:3: Error: Undefined name '
          "'clock'.",
    },
    _done(1, 'error'),
  ]),
  '',
);

void main() {
  late RecordingShell shell;
  late WorkspaceStepTestRunner runner;

  setUp(() {
    shell = RecordingShell();
    runner = WorkspaceStepTestRunner(
      ws: Workspace('/w', shell, files: MemoryFileStore()),
    );
  });

  test('a green test file passes with no failure kind', () async {
    shell.on((String exe, List<String> a) => a.contains('test'), _kGreen);

    final StepTestResult r = await runner.run(_kTree, const <String>[_kFile]);

    expect(r.passes, isTrue);
    expect(r.failure, isNull);
  });

  test('a red test file fails as an assertion', () async {
    shell.on(
      (String exe, List<String> a) => a.contains('test'),
      _kAssertionFailure,
    );

    final StepTestResult r = await runner.run(_kTree, const <String>[_kFile]);

    expect(r.passes, isFalse);
    expect(r.failure, TestFailureKind.assertion);
  });

  test('a load error fails as a compile error, not an assertion', () async {
    shell.on(
      (String exe, List<String> a) => a.contains('test'),
      _kCompileFailure,
    );

    final StepTestResult r = await runner.run(_kTree, const <String>[_kFile]);

    expect(r.passes, isFalse);
    expect(r.failure, TestFailureKind.compile);
  });

  test('runs only the step test files, inside the scratch tree', () async {
    shell.on((String exe, List<String> a) => a.contains('test'), _kGreen);

    await runner.run(_kTree, const <String>[_kFile]);

    expect(shell.calls, hasLength(1));
    final List<String> args = shell.calls.single.$2.cast<String>();
    expect(args.where((String a) => a.endsWith('_test.dart')), <String>[
      _kFile,
    ]);
    expect(shell.cwds.single, _kTree);
  });
}
