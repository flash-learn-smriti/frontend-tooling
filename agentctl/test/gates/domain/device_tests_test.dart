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

const String _kDeviceFile = 'integration_test/flows/b_test.dart';
const String _kUnitFile = 'test/a_test.dart';
const String _kFailedName = 'desktop: a fresh install lands on Welcome (A1)';

bool _isDevice(String exe, List<dynamic> args) => args.contains('-d');

String _events(List<(int, String, String?)> cases) {
  final List<String> lines = <String>[
    'Building Linux application...',
    '✓ Built build/linux/x64/debug/bundle/smriti',
    jsonEncode(<String, Object>{
      'type': 'suite',
      'suite': <String, Object>{
        'id': 0,
        'path': '/w/packages/demo/$_kDeviceFile',
      },
    }),
  ];
  for (final (int id, String name, String? error) in cases) {
    lines.add(
      jsonEncode(<String, Object>{
        'type': 'testStart',
        'test': <String, Object>{'id': id, 'name': name, 'suiteID': 0},
      }),
    );
    if (error != null) {
      lines.add(
        jsonEncode(<String, Object>{
          'type': 'error',
          'testID': id,
          'error': error,
          'stackTrace': '',
          'isFailure': false,
        }),
      );
    }
    lines.add(
      jsonEncode(<String, Object>{
        'type': 'testDone',
        'testID': id,
        'result': error == null ? 'success' : 'error',
        'skipped': false,
        'hidden': false,
      }),
    );
  }
  final bool ok = cases.every(((int, String, String?) c) => c.$3 == null);
  lines.add(jsonEncode(<String, Object>{'type': 'done', 'success': ok}));
  return lines.join('\n');
}

({Workspace ws, RecordingShell shell, List<String> log}) _setup({
  DisplayUnavailable? failure,
}) {
  final List<String> log = <String>[];
  final RecordingShell shell = RecordingShell();
  final Workspace ws = Workspace(
    '/w',
    shell,
    files: MemoryFileStore(),
    devices: DeviceRuns(
      display: () => FakeDisplay(log: log, failure: failure),
    ),
  );
  return (ws: ws, shell: shell, log: log);
}

TestRun _run(int exit, List<String> names) => TestRun(
  exit,
  <TestOutcome>[
    for (final String n in names) TestOutcome(n, 'f')..result = 'success',
  ],
  const <String>[],
  '',
);

void main() {
  test('a test/ file runs as before, with no display started (A5)', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    final TestRun run = await runFlutterTests(s.ws, 'packages/demo', <String>[
      _kUnitFile,
    ]);
    expect(run.exitCode, 0);
    expect(s.shell.calls, hasLength(1));
    expect(s.shell.calls.single.$2, <String>[
      'test',
      '--no-pub',
      '--reporter',
      'json',
      '--timeout',
      '60s',
      _kUnitFile,
    ]);
    expect(s.shell.envs.single, <String, String>{'CI': 'false'});
    expect(s.log, isEmpty);
  });

  test('an integration file runs alone with -d linux, no --timeout, display env and file timeout (A5)', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    s.shell.onCall(
      _isDevice,
      (_) => ProcResult(
        0,
        _events(<(int, String, String?)>[(1, 'a case', null)]),
        '',
      ),
    );
    final TestRun run = await runFlutterTests(s.ws, 'packages/demo', <String>[
      _kUnitFile,
      _kDeviceFile,
    ]);
    expect(s.shell.calls, hasLength(2));
    expect(s.shell.calls[0].$2, contains(_kUnitFile));
    expect(s.shell.envs[0], <String, String>{'CI': 'false'});
    expect(s.shell.calls[1].$1, 'flutter');
    expect(s.shell.calls[1].$2, <String>[
      'test',
      '--no-pub',
      '-d',
      'linux',
      '--reporter',
      'json',
      _kDeviceFile,
    ]);
    expect(s.shell.envs[1], <String, String>{
      'CI': 'false',
      ...kFakeDisplayEnv,
    });
    expect(s.shell.cwds[1], '/w/packages/demo');
    expect(s.shell.timeouts[1], const Duration(minutes: 30));
    expect(s.log, <String>['start', 'stop']);
    expect(run.tests.map((TestOutcome t) => t.name), contains('a case'));
  });

  test('the display is stopped after the device run, also when it timed '
      'out (A5)', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    s.shell.onCall(_isDevice, (_) => const ProcResult(124, '', ''));
    final TestRun run = await runDeviceTest(
      s.ws,
      'packages/demo',
      _kDeviceFile,
    );
    expect(run.exitCode, 124);
    expect(s.log, <String>['start', 'stop']);
    expect(s.shell.calls, hasLength(1));
  });

  test('combineRuns keeps every case in order and the first non-zero exit '
      'code (property)', () {
    final Random random = Random(7);
    for (int i = 0; i < 200; i++) {
      final int runCount = random.nextInt(5);
      final List<TestRun> runs = <TestRun>[
        for (int r = 0; r < runCount; r++)
          _run(random.nextInt(2), () {
            final int caseCount = random.nextInt(4);
            return <String>[
              for (int c = 0; c < caseCount; c++)
                'case ${random.nextInt(1000)}',
            ];
          }()),
      ];
      final TestRun combined = combineRuns(runs);
      expect(combined.tests.map((TestOutcome t) => t.name), <String>[
        for (final TestRun r in runs) ...r.tests.map((TestOutcome t) => t.name),
      ]);
      expect(
        combined.exitCode,
        runs
            .map((TestRun r) => r.exitCode)
            .firstWhere((int c) => c != 0, orElse: () => 0),
      );
    }
  });

  test('a failing device case keeps its planned name among build lines '
      'that are not JSON (A7)', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    s.shell.onCall(
      _isDevice,
      (_) => ProcResult(
        1,
        _events(<(int, String, String?)>[
          (1, 'desktop: other case (A2)', null),
          (2, _kFailedName, 'x'),
        ]),
        '',
      ),
    );
    final TestRun run = await runDeviceTest(
      s.ws,
      'packages/demo',
      _kDeviceFile,
    );
    expect(run.loadErrors, isEmpty);
    expect(run.failing.map((TestOutcome t) => t.name), <String>[_kFailedName]);
    expect(
      run.tests
          .where((TestOutcome t) => t.passed)
          .map((TestOutcome t) => t.name),
      <String>['desktop: other case (A2)'],
    );
    expect(run.failing.single.matches(_kFailedName), isTrue);
  });

  group('one process per case', () {
    const String twoCases = '''
void main() {
  testWidgets(
    'desktop: a case (A1)',
    (WidgetTester tester) async {},
  );
  testWidgets('mobile: a case (A1)', (WidgetTester tester) async {});
}
''';

    List<String> deviceArgs(RecordingShell shell) => <String>[
      for (final (String, List<dynamic>) c in shell.calls)
        if (_isDevice(c.$1, c.$2)) c.$2.join(' '),
    ];

    test('each top-level case runs alone, by its exact name, on its own '
        'display, and the runs combine', () async {
      final ({List<String> log, RecordingShell shell, Workspace ws}) s =
          _setup();
      s.ws.write('packages/demo/$_kDeviceFile', twoCases);
      int call = 0;
      s.shell.onCall(_isDevice, (_) {
        call++;
        return call == 1
            ? ProcResult(
                0,
                _events(<(int, String, String?)>[
                  (1, 'desktop: a case (A1)', null),
                ]),
                '',
              )
            : ProcResult(
                1,
                _events(<(int, String, String?)>[
                  (1, 'mobile: a case (A1)', 'x'),
                ]),
                '',
              );
      });

      final TestRun run = await runDeviceTest(
        s.ws,
        'packages/demo',
        _kDeviceFile,
      );

      expect(deviceArgs(s.shell), <String>[
        'test --no-pub -d linux --reporter json --name ^desktop: a case \\(A1\\)\$ $_kDeviceFile',
        'test --no-pub -d linux --reporter json --name ^mobile: a case \\(A1\\)\$ $_kDeviceFile',
      ]);
      expect(s.log, <String>['start', 'stop', 'start', 'stop']);
      expect(run.exitCode, 1);
      expect(run.tests.map((TestOutcome t) => t.name), <String>[
        'desktop: a case (A1)',
        'mobile: a case (A1)',
      ]);
      expect(run.failing.map((TestOutcome t) => t.name), <String>[
        'mobile: a case (A1)',
      ]);
    });

    for (final (String label, String source) in <(String, String)>[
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
        final ({List<String> log, RecordingShell shell, Workspace ws}) s =
            _setup();
        s.ws.write('packages/demo/$_kDeviceFile', source);
        s.shell.onCall(
          _isDevice,
          (_) => ProcResult(
            0,
            _events(<(int, String, String?)>[(1, 'a', null)]),
            '',
          ),
        );

        await runDeviceTest(s.ws, 'packages/demo', _kDeviceFile);

        expect(deviceArgs(s.shell), <String>[
          'test --no-pub -d linux --reporter json $_kDeviceFile',
        ]);
      });
    }
  });

  test('a DisplayUnavailable propagates and no flutter command runs '
      '(A6)', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup(
      failure: DisplayUnavailable('Xvfb missing'),
    );
    await expectLater(
      runFlutterTests(s.ws, 'packages/demo', <String>[_kDeviceFile]),
      throwsA(isA<DisplayUnavailable>()),
    );
    expect(s.shell.calls, isEmpty);
  });

  test('a verify command runs with LINT_BASE empty, so lint skips the change rules', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    await runVerifyCommand(s.ws, 'just lint');
    expect(s.shell.calls.single.$2, <String>['-c', 'just lint']);
    expect(s.shell.envs.single, containsPair('LINT_BASE', ''));
  });

  test('a device verify command also runs with LINT_BASE empty', () async {
    final ({List<String> log, RecordingShell shell, Workspace ws}) s = _setup();
    await runVerifyCommand(s.ws, 'flutter test -d linux $_kDeviceFile');
    expect(s.shell.envs.single, containsPair('LINT_BASE', ''));
  });
}
