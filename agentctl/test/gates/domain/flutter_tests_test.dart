import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

String _events(List<Map<String, Object?>> events) =>
    events.map(jsonEncode).join('\n');

(Workspace, RecordingShell) _packageWorkspace(String pubspec) {
  final Directory root = Directory.systemTemp.createTempSync(
    'agentctl_flutter_tests_',
  );
  addTearDown(() => root.deleteSync(recursive: true));
  File(p.join(root.path, 'packages/x/pubspec.yaml'))
    ..createSync(recursive: true)
    ..writeAsStringSync(pubspec);
  final RecordingShell shell = RecordingShell();
  return (Workspace(root.path, shell, files: const IoFileStore()), shell);
}

const String _kDartPubspec = 'name: x\ndev_dependencies:\n  test: ^1.0.0\n';
const String _kFlutterPubspec =
    'name: x\ndev_dependencies:\n  flutter_test:\n    sdk: flutter\n';

void main() {
  group('the test runner', () {
    test('runFlutterTests runs dart test --reporter json in a package without '
        'the Flutter SDK (A18)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kDartPubspec,
      );
      await runFlutterTests(ws, 'packages/x', <String>['test/a_test.dart']);
      expect(shell.calls.single.$1, 'dart');
      expect(shell.calls.single.$2, <String>[
        'test',
        '--reporter',
        'json',
        '--timeout',
        '60s',
        'test/a_test.dart',
      ]);
      expect(shell.envs.single, gateTestEnv);
    });

    test('(guard) runFlutterTests runs flutter test --no-pub in a Flutter '
        'package (A28)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kFlutterPubspec,
      );
      await runFlutterTests(ws, 'packages/x', <String>['test/a_test.dart']);
      expect(shell.calls.single.$1, 'flutter');
      expect(shell.calls.single.$2, <String>[
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
        'test/a_test.dart',
      ]);
    });

    test('a dart test resolution failure is reported as an infra failure, not '
        'failing cases', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kDartPubspec,
      );
      shell.on(
        (String exe, _) => exe == 'dart',
        const ProcResult(
          1,
          '',
          'Got socket error trying to find package test at https://pub.dev.',
        ),
      );
      final TestRun run = await runFlutterTests(ws, 'packages/x');
      expect(run.failing, isEmpty);
      expect(run.compiled, isFalse);
      expect(run.allPassed, isFalse);
      expect(run.loadErrors.single, contains('resolve'));
      expect(run.rawTail, contains('Got socket error'));
    });

    test('runPackageTests with coverage runs dart test --coverage-path '
        'in a package without Flutter (A3)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kDartPubspec,
      );
      await runPackageTests(ws, 'packages/x', coverage: true);
      expect(shell.calls.single.$1, 'dart');
      expect(shell.calls.single.$2, <String>[
        'test',
        '--reporter',
        'json',
        '--concurrency=2',
        '--coverage-path=coverage/lcov.info',
      ]);
    });

    test('a dart test coverage run is capped at --concurrency=2: test_core '
        'drops suites at the default', () async {
      for (final (int asked, int sent) in <(int, int)>[(6, 2), (1, 1)]) {
        final (Workspace ws, RecordingShell shell) = _packageWorkspace(
          _kDartPubspec,
        );
        await runPackageTests(
          ws,
          'packages/x',
          coverage: true,
          concurrency: asked,
        );
        final Iterable<String> concurrency = shell.calls.single.$2
            .cast<String>()
            .where((String a) => a.startsWith('--concurrency='));
        expect(concurrency, <String>[
          '--concurrency=$sent',
        ], reason: 'asked $asked');
      }
    });

    test('(guard) a flutter coverage run keeps the concurrency it was '
        'given', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kFlutterPubspec,
      );
      await runPackageTests(ws, 'packages/x', coverage: true, concurrency: 6);
      expect(shell.calls.single.$2, contains('--concurrency=6'));
    });

    test('runPackageTests passes --concurrency=N to flutter test and dart test '
        'when given (A14)', () async {
      for (final (String pubspec, String exe) in <(String, String)>[
        (_kDartPubspec, 'dart'),
        (_kFlutterPubspec, 'flutter'),
      ]) {
        final (Workspace ws, RecordingShell shell) = _packageWorkspace(pubspec);
        await runPackageTests(ws, 'packages/x', concurrency: 3);
        expect(shell.calls.single.$1, exe);
        expect(shell.calls.single.$2, contains('--concurrency=3'));
      }
    });

    test('runPackageTests without coverage passes no coverage flag to dart '
        'test (A3)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kDartPubspec,
      );
      await runPackageTests(ws, 'packages/x');
      expect(shell.calls.single.$1, 'dart');
      expect(shell.calls.single.$2, <String>['test', '--reporter', 'json']);
    });

    test('(guard) runPackageTests with coverage still runs flutter test '
        '--coverage in a Flutter package (A3)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kFlutterPubspec,
      );
      await runPackageTests(ws, 'packages/x', coverage: true);
      expect(shell.calls.single.$1, 'flutter');
      expect(shell.calls.single.$2, <String>[
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--coverage',
      ]);
    });

    test('a dart test coverage run settles on the reporter done event '
        '(test_core leaves isolates open)', () async {
      final (Workspace ws, RecordingShell shell) = _packageWorkspace(
        _kDartPubspec,
      );
      await runPackageTests(ws, 'packages/x', coverage: true);
      final Settle settle = shell.settles.single!;
      expect(
        jsonEncode(<String, Object>{
          'success': true,
          'type': 'done',
          'time': 1,
        }),
        contains(settle.line),
      );
      expect(
        jsonEncode(<String, Object>{
          'type': 'testDone',
          'testID': 3,
          'result': 'success',
        }),
        isNot(contains(settle.line)),
      );
    });

    test('(guard) runs without dart test coverage do not settle', () async {
      final (Workspace dartWs, RecordingShell dartShell) = _packageWorkspace(
        _kDartPubspec,
      );
      await runPackageTests(dartWs, 'packages/x');
      final (Workspace flutterWs, RecordingShell flutterShell) =
          _packageWorkspace(_kFlutterPubspec);
      await runPackageTests(flutterWs, 'packages/x', coverage: true);
      expect(
        <Settle?>[dartShell.settles.single, flutterShell.settles.single],
        <Matcher>[isNull, isNull],
      );
    });
  });

  group('a settled run', () {
    final Map<String, Object> passing = <String, Object>{
      'type': 'testStart',
      'test': <String, Object>{'id': 1, 'name': 'a', 'suiteID': 0},
    };
    final Map<String, Object> passed = <String, Object>{
      'type': 'testDone',
      'testID': 1,
      'result': 'success',
    };

    test('passes when its done event reports success', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          ProcResult.settledCode,
          _events(<Map<String, Object?>>[
            passing,
            passed,
            <String, Object?>{'type': 'done', 'success': true},
          ]),
          '',
        ),
      );
      expect((run.exitCode, run.allPassed), (0, true));
    });

    test('fails when its done event reports failure', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          ProcResult.settledCode,
          _events(<Map<String, Object?>>[
            passing,
            passed,
            <String, Object?>{'type': 'done', 'success': false},
          ]),
          '',
        ),
      );
      expect(run.allPassed, isFalse);
      expect(run.exitCode, isNot(0));
    });
  });

  test('parses outcomes, hides passing load tests, keeps errors', () {
    final TestRun run = TestRun.parse(
      ProcResult(
        1,
        _events(<Map<String, Object?>>[
          <String, Object?>{
            'type': 'suite',
            'suite': <String, Object>{'id': 0, 'path': '/r/p/test/a_test.dart'},
          },
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 1,
              'name': 'loading /r/p/test/a_test.dart',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 1,
            'result': 'success',
            'hidden': true,
          },
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 2,
              'name': 'Search returns titles',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'error',
            'testID': 2,
            'error': 'UnimplementedError: tdd-stub',
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 2,
            'result': 'error',
            'hidden': false,
          },
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 3,
              'name': 'Search is empty',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 3,
            'result': 'success',
            'hidden': false,
          },
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 4,
              'name': '(setUpAll)',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 4,
            'result': 'success',
            'hidden': true,
          },
        ]),
        '',
      ),
    );
    expect(run.compiled, isTrue);
    expect(run.tests.map((TestOutcome t) => t.name), <String>[
      'Search returns titles',
      'Search is empty',
    ]);
    expect(run.failing.single.errors.single, contains('tdd-stub'));
    expect(run.failing.single.file, '/r/p/test/a_test.dart');
    expect(run.allPassed, isFalse);
  });

  test('a suite that fails to load is a compile error', () {
    final TestRun run = TestRun.parse(
      ProcResult(
        1,
        _events(<Map<String, Object?>>[
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 1,
              'name': 'loading test/a_test.dart',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'error',
            'testID': 1,
            'error': "Error: Method not found: 'searchCards'.",
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 1,
            'result': 'error',
            'hidden': false,
          },
        ]),
        '',
      ),
    );
    expect(run.compiled, isFalse);
    expect(run.loadErrors.single, contains('searchCards'));
  });

  test('a case named "loading …" is a test, not a load error', () {
    final TestRun run = TestRun.parse(
      ProcResult(
        1,
        _events(<Map<String, Object?>>[
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 1,
              'name': 'loading swaps to the options in one frame',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'error',
            'testID': 1,
            'error': 'Expected: false',
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 1,
            'result': 'failure',
            'hidden': false,
          },
        ]),
        '',
      ),
    );
    expect(run.compiled, isTrue);
    expect(
      run.failing.single.name,
      'loading swaps to the options in one frame',
    );
  });

  test('matches a case by exact name or after its group prefix', () {
    final TestOutcome t = TestOutcome('SearchCards returns titles', 'f');
    expect(t.matches('returns titles'), isTrue);
    expect(t.matches('SearchCards returns titles'), isTrue);
    expect(t.matches('itles'), isFalse);
  });

  test('runs with CI=false so the Linux goldens are checked too', () async {
    final RecordingShell shell = RecordingShell();
    await runFlutterTests(
      Workspace('/ws', shell, files: const IoFileStore()),
      'packages/x',
    );
    expect(shell.calls.single.$1, 'flutter');
    expect(shell.envs.single, <String, String>{'CI': 'false'});
  });

  test("a widget test keeps the framework's exception report as its error", () {
    final TestRun run = TestRun.parse(
      ProcResult(
        1,
        _events(<Map<String, Object?>>[
          <String, Object?>{
            'type': 'suite',
            'suite': <String, Object>{'id': 0, 'path': '/r/p/test/a_test.dart'},
          },
          <String, Object?>{
            'type': 'testStart',
            'test': <String, Object>{
              'id': 1,
              'name': 'opens the sheet',
              'suiteID': 0,
            },
          },
          <String, Object?>{
            'type': 'print',
            'testID': 1,
            'message': 'Error while creating X',
          },
          <String, Object?>{
            'type': 'print',
            'testID': 1,
            'message':
                '══╡ EXCEPTION CAUGHT BY WIDGETS LIBRARY ╞═══\n'
                'The following StateError was thrown building Dialog:\n'
                'Bad state: GetIt: Object/factory with type DeckDao is not '
                'registered inside GetIt.',
          },
          <String, Object?>{
            'type': 'error',
            'testID': 1,
            'error':
                'Test failed. See exception logs above.\n'
                'The test description was: opens the sheet',
          },
          <String, Object?>{
            'type': 'testDone',
            'testID': 1,
            'result': 'error',
            'hidden': false,
          },
        ]),
        '',
      ),
    );
    final List<String> errors = run.failing.single.errors;
    expect(errors, hasLength(2), reason: 'other prints are not errors');
    expect(errors.first, contains('is not registered inside GetIt'));
    expect(failureKind(errors.first), FailureKind.harness);
    expect(errors.last, startsWith('Test failed.'));
  });

  group('failureKind', () {
    const Map<FailureKind, List<String>> fixtures = <FailureKind, List<String>>{
      FailureKind.stub: <String>[
        'UnimplementedError: tdd-stub\npackage:demo/demo.dart 3:3 answer',
      ],
      FailureKind.assertion: <String>[
        'Expected: <42>\n  Actual: <0>\n',
        'Expected: a list with length <2>\n  Actual: []\n   Which: has length 0',
        'No matching calls (actual calls: ...)',
        'The expected call was not called: repo.fetch()',
        'TestFailure: Expected exactly one match',
      ],
      FailureKind.harness: <String>[
        'Bad state: A test tried to use `any` or `captureAny` on a parameter of type `Deck`, but registerFallbackValue was not called to register a fallback value for `Deck`.',
        "MissingStubError: 'fetch'\nNo stub was found which matches the arguments",
        "type 'Null' is not a subtype of type 'Future<Either<Failure, Deck>>'",
        'Bad state: GetIt: Object/factory with type FetchDeck is not registered inside GetIt.',
        'No MaterialLocalizations found.\nBadge widgets require MaterialLocalizations to be provided by a Localizations widget.',
        'No Localizations widget found.',
        'No Material widget found.',
        'No Directionality widget found.',
        'MediaQuery.of() called with a context that does not contain a MediaQuery. No MediaQuery ancestor could be found',
        'Null check operator used on a null value\nDeckTheme.of  ThemeExtension<DeckTheme> was null',
        'Null check operator used on a null value',
        'ProviderNotFoundException: Error: Could not find the correct Provider',
        'BlocProvider.of() called with a context that does not contain a DeckBloc.',
        'pumpAndSettle timed out',
        'Test timed out after 60 seconds.',
        'TimeoutException after 0:00:30.000000: Test timed out',
        'A Timer is still pending even after the widget tree was disposed.',
        "LateInitializationError: Local 'bloc' has not been initialized.",
      ],
      FailureKind.unknown: <String>[
        '',
        'RangeError (index): Invalid value: Only valid value is 0: 3',
        'FormatException: Unexpected character',
      ],
    };

    for (final MapEntry<FailureKind, List<String>>(
          key: FailureKind kind,
          value: List<String> messages,
        )
        in fixtures.entries) {
      for (final String message in messages) {
        test('${kind.name}: ${message.split('\n').first}', () {
          expect(failureKind(message), kind);
        });
      }
    }

    test('a stub that also mentions a harness phrase is a stub', () {
      expect(
        failureKind(
          'UnimplementedError: tdd-stub (No MaterialLocalizations found)',
        ),
        FailureKind.stub,
      );
    });

    test('a harness error beats an assertion phrase', () {
      expect(
        failureKind('registerFallbackValue was not called\nExpected: x'),
        FailureKind.harness,
      );
    });

    test('a harness error carries the hint for its fix', () {
      expect(
        harnessHint('registerFallbackValue was not called'),
        contains('flutter_test_config.dart'),
      );
      expect(harnessHint('Expected: <1>'), isNull);
    });
  });
}
