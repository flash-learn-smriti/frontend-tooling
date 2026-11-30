import 'dart:convert';
import 'dart:math';

import 'package:agentctl/src/gates/domain/device_tests.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/fake_display.dart';
import '../../support/recording_shell.dart';

const _deviceFile = 'integration_test/flows/b_test.dart';
const _unitFile = 'test/a_test.dart';
const _failedName = 'desktop: a fresh install lands on Welcome (A1)';

bool _isDevice(String exe, List<String> args) => args.contains('-d');

String _events(List<(int, String, String?)> cases) {
  final lines = <String>[
    'Building Linux application...',
    '✓ Built build/linux/x64/debug/bundle/smriti',
    jsonEncode({
      'type': 'suite',
      'suite': {'id': 0, 'path': '/w/packages/demo/$_deviceFile'},
    }),
  ];
  for (final (id, name, error) in cases) {
    lines.add(
      jsonEncode({
        'type': 'testStart',
        'test': {'id': id, 'name': name, 'suiteID': 0},
      }),
    );
    if (error != null) {
      lines.add(
        jsonEncode({
          'type': 'error',
          'testID': id,
          'error': error,
          'stackTrace': '',
          'isFailure': false,
        }),
      );
    }
    lines.add(
      jsonEncode({
        'type': 'testDone',
        'testID': id,
        'result': error == null ? 'success' : 'error',
        'skipped': false,
        'hidden': false,
      }),
    );
  }
  final ok = cases.every((c) => c.$3 == null);
  lines.add(jsonEncode({'type': 'done', 'success': ok}));
  return lines.join('\n');
}

({Workspace ws, RecordingShell shell, List<String> log}) _setup({
  DisplayUnavailable? failure,
}) {
  final log = <String>[];
  final shell = RecordingShell();
  final ws = Workspace(
    '/w',
    shell,
    files: MemoryFileStore(),
    devices: DeviceRuns(
      display: () => FakeDisplay(log: log, failure: failure),
      fileTimeout: const Duration(minutes: 30),
    ),
  );
  return (ws: ws, shell: shell, log: log);
}

TestRun _run(int exit, List<String> names) => TestRun(
  exit,
  [for (final n in names) TestOutcome(n, 'f')..result = 'success'],
  const [],
  '',
);

void main() {
  test('a test/ file runs as before, with no display started (A5)', () async {
    final s = _setup();
    final run = await runFlutterTests(s.ws, 'packages/demo', [_unitFile]);
    expect(run.exitCode, 0);
    expect(s.shell.calls, hasLength(1));
    expect(s.shell.calls.single.$2, [
      'test',
      '--no-pub',
      '--reporter',
      'json',
      '--timeout',
      '60s',
      _unitFile,
    ]);
    expect(s.shell.envs.single, {'CI': 'false'});
    expect(s.log, isEmpty);
  });

  test('an integration file runs alone with -d linux and no --timeout, '
      'the display env and the file timeout (A5)', () async {
    final s = _setup();
    s.shell.onCall(
      _isDevice,
      (_) => ProcResult(0, _events([(1, 'a case', null)]), ''),
    );
    final run = await runFlutterTests(s.ws, 'packages/demo', [
      _unitFile,
      _deviceFile,
    ]);
    expect(s.shell.calls, hasLength(2));
    expect(s.shell.calls[0].$2, contains(_unitFile));
    expect(s.shell.envs[0], {'CI': 'false'});
    expect(s.shell.calls[1].$1, 'flutter');
    expect(s.shell.calls[1].$2, [
      'test',
      '--no-pub',
      '-d',
      'linux',
      '--reporter',
      'json',
      _deviceFile,
    ]);
    expect(s.shell.envs[1], {'CI': 'false', ...fakeDisplayEnv});
    expect(s.shell.cwds[1], '/w/packages/demo');
    expect(s.shell.timeouts[1], const Duration(minutes: 30));
    expect(s.log, ['start', 'stop']);
    expect(run.tests.map((t) => t.name), contains('a case'));
  });

  test('the display is stopped after the device run, also when it timed '
      'out (A5)', () async {
    final s = _setup();
    s.shell.onCall(_isDevice, (_) => const ProcResult(124, '', ''));
    final run = await runDeviceTest(s.ws, 'packages/demo', _deviceFile);
    expect(run.exitCode, 124);
    expect(s.log, ['start', 'stop']);
    expect(s.shell.calls, hasLength(1));
  });

  test('combineRuns keeps every case in order and the first non-zero exit '
      'code (property)', () {
    final random = Random(7);
    for (var i = 0; i < 200; i++) {
      final int runCount = random.nextInt(5);
      final runs = [
        for (var r = 0; r < runCount; r++)
          _run(random.nextInt(2), () {
            final int caseCount = random.nextInt(4);
            return [
              for (var c = 0; c < caseCount; c++)
                'case ${random.nextInt(1000)}',
            ];
          }()),
      ];
      final combined = combineRuns(runs);
      expect(combined.tests.map((t) => t.name), [
        for (final r in runs) ...r.tests.map((t) => t.name),
      ]);
      expect(
        combined.exitCode,
        runs.map((r) => r.exitCode).firstWhere((c) => c != 0, orElse: () => 0),
      );
    }
  });

  test('a failing device case keeps its planned name among build lines '
      'that are not JSON (A7)', () async {
    final s = _setup();
    s.shell.onCall(
      _isDevice,
      (_) => ProcResult(
        1,
        _events([(1, 'desktop: other case (A2)', null), (2, _failedName, 'x')]),
        '',
      ),
    );
    final run = await runDeviceTest(s.ws, 'packages/demo', _deviceFile);
    expect(run.loadErrors, isEmpty);
    expect(run.failing.map((t) => t.name), [_failedName]);
    expect(run.tests.where((t) => t.passed).map((t) => t.name), [
      'desktop: other case (A2)',
    ]);
    expect(run.failing.single.matches(_failedName), isTrue);
  });

  group('one process per case', () {
    const twoCases = '''
void main() {
  testWidgets(
    'desktop: a case (A1)',
    (WidgetTester tester) async {},
  );
  testWidgets('mobile: a case (A1)', (WidgetTester tester) async {});
}
''';

    List<String> deviceArgs(RecordingShell shell) => [
      for (final c in shell.calls)
        if (_isDevice(c.$1, c.$2)) c.$2.join(' '),
    ];

    test('each top-level case runs alone, by its exact name, on its own '
        'display, and the runs combine', () async {
      final s = _setup();
      s.ws.write('packages/demo/$_deviceFile', twoCases);
      var call = 0;
      s.shell.onCall(_isDevice, (_) {
        call++;
        return call == 1
            ? ProcResult(0, _events([(1, 'desktop: a case (A1)', null)]), '')
            : ProcResult(1, _events([(1, 'mobile: a case (A1)', 'x')]), '');
      });

      final run = await runDeviceTest(s.ws, 'packages/demo', _deviceFile);

      expect(deviceArgs(s.shell), [
        r'test --no-pub -d linux --reporter json '
            r'--name ^desktop: a case \(A1\)$ '
            '$_deviceFile',
        r'test --no-pub -d linux --reporter json '
            r'--name ^mobile: a case \(A1\)$ '
            '$_deviceFile',
      ]);
      expect(s.log, ['start', 'stop', 'start', 'stop']);
      expect(run.exitCode, 1);
      expect(run.tests.map((t) => t.name), [
        'desktop: a case (A1)',
        'mobile: a case (A1)',
      ]);
      expect(run.failing.map((t) => t.name), ['mobile: a case (A1)']);
    });

    for (final (label, source) in [
      ('a single case', "void main() { testWidgets('one', (t) async {}); }"),
      (
        'a group',
        "void main() { group('g', () { testWidgets('a', (t) async {}); "
            "testWidgets('b', (t) async {}); }); }",
      ),
      (
        'an interpolated name',
        r"void main() { testWidgets('a $x', (t) async {}); "
            "testWidgets('b', (t) async {}); }",
      ),
    ]) {
      test('a file with $label runs whole, in one process', () async {
        final s = _setup();
        s.ws.write('packages/demo/$_deviceFile', source);
        s.shell.onCall(
          _isDevice,
          (_) => ProcResult(0, _events([(1, 'a', null)]), ''),
        );

        await runDeviceTest(s.ws, 'packages/demo', _deviceFile);

        expect(deviceArgs(s.shell), [
          'test --no-pub -d linux --reporter json $_deviceFile',
        ]);
      });
    }
  });

  test('a DisplayUnavailable propagates and no flutter command runs '
      '(A6)', () async {
    final s = _setup(failure: DisplayUnavailable('Xvfb missing'));
    await expectLater(
      runFlutterTests(s.ws, 'packages/demo', [_deviceFile]),
      throwsA(isA<DisplayUnavailable>()),
    );
    expect(s.shell.calls, isEmpty);
  });
}
