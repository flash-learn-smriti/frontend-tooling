import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/agent_tools.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/recording_shell.dart';

String _events(List<(String, bool, String)> tests) => <Map<String, Object>>[
  <String, Object>{
    'type': 'suite',
    'suite': <String, Object>{'id': 0, 'path': 'test/a_test.dart'},
  },
  for (final (int i, (String name, bool ok, String error))
      in tests.indexed) ...<Map<String, Object>>[
    <String, Object>{
      'type': 'testStart',
      'test': <String, Object>{'id': i + 1, 'name': name, 'suiteID': 0},
    },
    if (!ok) <String, Object>{'type': 'error', 'testID': i + 1, 'error': error},
    <String, Object>{
      'type': 'testDone',
      'testID': i + 1,
      'result': ok ? 'success' : 'failure',
    },
  ],
].map(jsonEncode).join('\n');

String _deviceEvents(String dir, {required bool failing}) =>
    <Map<String, Object>>[
      <String, Object>{
        'type': 'suite',
        'suite': <String, Object>{
          'id': 0,
          'path': '$dir/packages/demo/integration_test/flows/x_test.dart',
        },
      },
      <String, Object>{
        'type': 'testStart',
        'test': <String, Object>{
          'id': 1,
          'name': 'lands on Welcome',
          'suiteID': 0,
        },
      },
      if (failing)
        <String, Object>{'type': 'error', 'testID': 1, 'error': 'Expected: 3'},
      <String, Object>{
        'type': 'testDone',
        'testID': 1,
        'result': failing ? 'error' : 'success',
      },
    ].map(jsonEncode).join('\n');

void main() {
  late Directory dir;
  late RecordingShell shell;
  late Workspace ws;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agent_tools_');
    shell = RecordingShell();
    ws = Workspace(dir.path, shell, files: const IoFileStore())
      ..write('packages/demo/pubspec.yaml', 'name: demo\n$kFlutterPackageDeps')
      ..write(
        'packages/other/pubspec.yaml',
        'name: other\n$kFlutterPackageDeps',
      );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('t', () {
    test("runs each package's files there and reports only failures", () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            ('passes', true, ''),
            ('fails', false, 'Expected: 3\n  Actual: 2\n${'#trace\n' * 40}'),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
        'packages/other/test/b_test.dart',
      ]);
      expect(r.ok, isFalse);
      expect(
        shell.calls.map(((String, List<dynamic>) c) => c.$2.last),
        <String>['test/a_test.dart', 'test/b_test.dart'],
      );
      expect(r.data['passed'], 2);
      final List<dynamic> failing = r.data['failing']! as List<dynamic>;
      expect(failing, hasLength(2));
      final String first = failing.first as String;
      expect(first, startsWith('packages/demo/test/a_test.dart: fails'));
      expect(first, contains('Expected: 3'));
      expect(first.split('\n'), hasLength(10));
      expect(first, endsWith('… 34 more lines'));
    });

    test('passes when every test does', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          0,
          _events(<(String, bool, String)>[('passes', true, '')]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      expect(r.ok, isTrue);
      expect(r.summary, '1 passed');
    });

    test('rejects a path that is not a test file of a package', () async {
      expect(
        () => testFiles(ws, <String>['packages/demo/test/']),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('not a package test file'),
          ),
        ),
      );
    });

    test('rejects an empty list of test files', () async {
      expect(
        () => testFiles(ws, <String>[]),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('name the test files'),
          ),
        ),
      );
    });

    test('a failing case whose error is test-side is tagged with its harness '
        'hint', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            ('feeds', false, 'Bad state: Stream has already been listened to.'),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      final List<dynamic> failing = r.data['failing']! as List<dynamic>;
      final String first = failing.single as String;
      expect(
        first,
        startsWith(
          'packages/demo/test/a_test.dart: feeds [test-side: '
          'listen to the stream once, or make it a broadcast stream]',
        ),
      );
    });

    test('a test-side case with two test-side errors is tagged with the first '
        "error's harness hint", () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          <Map<String, Object>>[
            <String, Object>{
              'type': 'suite',
              'suite': <String, Object>{'id': 0, 'path': 'test/a_test.dart'},
            },
            <String, Object>{
              'type': 'testStart',
              'test': <String, Object>{'id': 1, 'name': 'feeds', 'suiteID': 0},
            },
            <String, Object>{
              'type': 'error',
              'testID': 1,
              'error': 'Bad state: Stream has already been listened to.',
            },
            <String, Object>{
              'type': 'error',
              'testID': 1,
              'error': 'There is already a verification in progress',
            },
            <String, Object>{
              'type': 'testDone',
              'testID': 1,
              'result': 'failure',
            },
          ].map(jsonEncode).join('\n'),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      final List<dynamic> failing = r.data['failing']! as List<dynamic>;
      expect(
        failing.single as String,
        startsWith(
          'packages/demo/test/a_test.dart: feeds [test-side: '
          'listen to the stream once, or make it a broadcast stream]',
        ),
      );
    });

    test('a failing case with a product-side assertion is not tagged '
        'test-side', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            ('adds', false, 'Expected: <1>\n  Actual: <2>'),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      final List<dynamic> failing = r.data['failing']! as List<dynamic>;
      expect(failing.single as String, isNot(contains('[test-side')));
    });

    test('a load error whose analyzer diagnostics are all under test/ is '
        'tagged test-side', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            (
              'loading test/foo_test.dart',
              false,
              "error • Undefined name 'x' • test/foo_test.dart:3:1 • "
                  'undefined_identifier',
            ),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/foo_test.dart',
      ]);
      final List<dynamic> loadErrors = r.data['load_errors']! as List<dynamic>;
      expect(loadErrors.single as String, contains('[test-side]'));
    });

    test('a load error whose analyzer diagnostics point at lib/ is not '
        'tagged test-side', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            (
              'loading test/foo_test.dart',
              false,
              "error • Undefined name 'x' • lib/foo.dart:3:1 • "
                  'undefined_identifier',
            ),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/foo_test.dart',
      ]);
      final List<dynamic> loadErrors = r.data['load_errors']! as List<dynamic>;
      expect(loadErrors.single as String, isNot(contains('[test-side')));
    });
  });

  group('t on integration files', () {
    const String file = 'packages/demo/integration_test/flows/x_test.dart';
    Workspace deviceWs(DisplayUnavailable? failure) => Workspace(
      dir.path,
      shell,
      files: const IoFileStore(),
      devices: DeviceRuns(display: () => FakeDisplay(failure: failure)),
    );

    test('t on an integration file with no display fails in the gates and runs no flutter (A14)', () async {
      await expectLater(
        testFiles(deviceWs(DisplayUnavailable('no socket')), <String>[file]),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            'device runs happen in the gates: no socket',
          ),
        ),
      );
      expect(shell.calls, isEmpty);
    });

    test(
      't on an integration file with a display runs it as a device run (A14)',
      () async {
        shell.on(
          (String exe, List<String> args) => exe == 'flutter',
          ProcResult(0, _deviceEvents(dir.path, failing: false), ''),
        );
        final GateResult r = await testFiles(deviceWs(null), <String>[file]);
        expect(r.ok, isTrue);
        expect(shell.calls.single.$2, contains('linux'));
        expect(
          shell.calls.single.$2.last,
          'integration_test/flows/x_test.dart',
        );
        expect(shell.envs.single['DISPLAY'], ':99');
      },
    );

    test('a failing integration case is listed under its integration_test '
        'path (A14, A20)', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(1, _deviceEvents(dir.path, failing: true), ''),
      );
      final GateResult r = await testFiles(deviceWs(null), <String>[file]);
      expect(r.ok, isFalse);
      final List<dynamic> failing = r.data['failing']! as List<dynamic>;
      expect(failing.single as String, startsWith('$file: lands on Welcome'));
    });
  });

  group('t results', () {
    test('a passing run reports only the passed count', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          0,
          _events(<(String, bool, String)>[('passes', true, '')]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      expect(r.data, <String, Object?>{'passed': 1});
    });

    test(
      'the summary counts passed and failed cases across packages',
      () async {
        shell.on(
          (String exe, List<String> args) => exe == 'flutter',
          ProcResult(
            1,
            _events(<(String, bool, String)>[
              ('passes', true, ''),
              ('fails', false, 'Expected: 3'),
            ]),
            '',
          ),
        );
        final GateResult r = await testFiles(ws, <String>[
          'packages/demo/test/a_test.dart',
          'packages/other/test/b_test.dart',
        ]);
        expect(r.summary, '2 passed, 2 failed');
        expect(r.data['passed'], 2);
      },
    );

    test('failing cases are listed at most ten, but the summary counts all '
        'of them', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            for (int i = 0; i < 11; i++) ('t$i', false, 'Expected: $i'),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/a_test.dart',
      ]);
      expect(r.summary, '0 passed, 11 failed');
      expect(r.data['failing'], hasLength(10));
    });

    test('a load error is named under its package and counted as did not '
        'compile', () async {
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(
          1,
          _events(<(String, bool, String)>[
            (
              'loading test/foo_test.dart',
              false,
              "error • Undefined name 'x' • lib/foo.dart:3:1 • "
                  'undefined_identifier',
            ),
          ]),
          '',
        ),
      );
      final GateResult r = await testFiles(ws, <String>[
        'packages/demo/test/foo_test.dart',
      ]);
      expect(r.ok, isFalse);
      expect(r.summary, contains('1 did not compile'));
      final List<dynamic> loadErrors = r.data['load_errors']! as List<dynamic>;
      expect(loadErrors.single as String, startsWith('packages/demo: loading'));
    });

    test(
      'a file that is not a *_test.dart is rejected with its path',
      () async {
        await expectLater(
          testFiles(ws, <String>['packages/demo/test/a.dart']),
          throwsA(
            isA<GateError>().having(
              (GateError e) => e.message,
              'message',
              't: packages/demo/test/a.dart is not a package test file '
                  '(*_test.dart)',
            ),
          ),
        );
      },
    );

    test('a test file outside every package is rejected', () async {
      await expectLater(
        testFiles(ws, <String>['lib/x_test.dart']),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            't: lib/x_test.dart is not a package test file (*_test.dart)',
          ),
        ),
      );
    });
  });

  group('gen', () {
    test('runs build_runner and gen-l10n in one package only', () async {
      ws
        ..write(
          'packages/demo/pubspec.yaml',
          'name: demo\ndev_dependencies:\n  build_runner: any\n',
        )
        ..write('packages/demo/l10n.yaml', 'arb-dir: lib/l10n\n');
      final GateResult r = await generate(ws, 'demo');
      expect(r.ok, isTrue);
      expect(
        shell.calls.map(
          ((String, List<dynamic>) c) => '${c.$1} ${c.$2.take(3).join(' ')}',
        ),
        <String>['dart run build_runner build', 'flutter gen-l10n'],
      );
    });

    test('passes no envied define to build_runner', () async {
      ws.write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndev_dependencies:\n  build_runner: any\n',
      );
      await generate(ws, 'demo');
      expect(shell.calls.first.$2.join(' '), isNot(contains('envied')));
      expect(shell.calls.first.$2.join(' '), isNot(contains('--define')));
    });

    test('reports only the error lines of a failed build', () async {
      ws.write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndev_dependencies:\n  build_runner: any\n',
      );
      shell.on(
        (String exe, List<String> args) => exe == 'dart',
        ProcResult(
          1,
          '${'[INFO] noise\n' * 50}[SEVERE] x.dart: bad annotation\n',
          '',
        ),
      );
      final GateResult r = await generate(ws, 'demo');
      expect(r.ok, isFalse);
      expect(r.data['errors'], <String>['[SEVERE] x.dart: bad annotation']);
    });

    test('a package with nothing to generate is a no-op', () async {
      final GateResult r = await generate(ws, 'other');
      expect(r.ok, isTrue);
      expect(shell.calls, isEmpty);
    });
  });
}
