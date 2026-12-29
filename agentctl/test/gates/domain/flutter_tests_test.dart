import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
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

  group('TestRun.parse edges', () {
    Map<String, Object?> start(int id, String name, {int suite = 0}) =>
        <String, Object?>{
          'type': 'testStart',
          'test': <String, Object?>{'id': id, 'name': name, 'suiteID': suite},
        };

    Map<String, Object?> done(
      int id,
      String result, {
      bool hidden = false,
      bool skipped = false,
    }) => <String, Object?>{
      'type': 'testDone',
      'testID': id,
      'result': result,
      'hidden': hidden,
      'skipped': skipped,
    };

    Map<String, Object?> error(int id, String message) => <String, Object?>{
      'type': 'error',
      'testID': id,
      'error': message,
    };

    final Map<String, Object?> doneSuccess = <String, Object?>{
      'type': 'done',
      'success': true,
    };

    test(
      'a skipped case is neither failing nor blocking an all-passed run',
      () {
        final TestRun run = TestRun.parse(
          ProcResult(
            ProcResult.settledCode,
            _events(<Map<String, Object?>>[
              start(1, 'answers 42'),
              done(1, 'error', skipped: true),
              doneSuccess,
            ]),
            '',
          ),
        );
        expect(run.tests.single.result, 'skipped');
        expect(run.failing, isEmpty);
        expect((run.exitCode, run.allPassed), (0, true));
      },
    );

    test('an error over 600 characters is cut to 600 and marked', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          1,
          _events(<Map<String, Object?>>[
            start(1, 'answers 42'),
            error(1, '${'x' * 600}yyy'),
            done(1, 'failure'),
          ]),
          '',
        ),
      );
      expect(run.failing.single.errors.single, '${'x' * 600}…');
    });

    test('a failed load names the file and joins its errors', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          1,
          _events(<Map<String, Object?>>[
            start(1, 'loading test/a_test.dart'),
            error(1, 'Error: one'),
            error(1, 'Error: two'),
            done(1, 'error'),
          ]),
          '',
        ),
      );
      expect(run.loadErrors, <String>[
        'loading test/a_test.dart: Error: one\nError: two',
      ]);
    });

    test('a case keeps its suite path, or none when the suite is unknown, in '
        'start order', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          ProcResult.settledCode,
          _events(<Map<String, Object?>>[
            <String, Object?>{
              'type': 'suite',
              'suite': <String, Object>{
                'id': 0,
                'path': '/r/p/test/a_test.dart',
              },
            },
            start(5, 'b'),
            start(2, 'a', suite: 9),
            done(5, 'success'),
            done(2, 'success'),
            doneSuccess,
          ]),
          '',
        ),
      );
      expect(run.tests.map((TestOutcome t) => t.name), <String>['b', 'a']);
      expect(run.tests.map((TestOutcome t) => t.file), <String>[
        '/r/p/test/a_test.dart',
        '',
      ]);
    });

    test('lines that are not events, and events for unknown tests, are '
        'ignored', () {
      final String stdout =
          '${_events(<Map<String, Object?>>[start(1, 'answers 42'), done(1, 'success'), error(7, 'boom'), done(7, 'failure')])}\n'
          'not json\n'
          '{broken\n'
          '[1,2]\n'
          '{"type":"mystery"}\n'
          '${jsonEncode(doneSuccess)}';
      final TestRun run = TestRun.parse(
        ProcResult(ProcResult.settledCode, stdout, ''),
      );
      expect(run.tests.single.result, 'success');
      expect(run.tests.single.errors, isEmpty);
      expect(run.loadErrors, isEmpty);
      expect((run.exitCode, run.allPassed), (0, true));
    });

    test('an unsettled run keeps its exit code over the reporter verdict', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          1,
          _events(<Map<String, Object?>>[
            start(1, 'answers 42'),
            done(1, 'success'),
            doneSuccess,
          ]),
          '',
        ),
      );
      expect((run.exitCode, run.allPassed), (1, false));
    });

    test('a settled run with no done event keeps the settled code', () {
      final TestRun run = TestRun.parse(
        ProcResult(
          ProcResult.settledCode,
          _events(<Map<String, Object?>>[
            start(1, 'answers 42'),
            done(1, 'success'),
          ]),
          '',
        ),
      );
      expect(run.exitCode, ProcResult.settledCode);
      expect(run.allPassed, isFalse);
    });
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
        'Bad state: A test tried to use `any` on a parameter of type `Deck`, but registerFallbackValue was not previously called.',
        'No matching calls.\nAll calls:\n  repo.fetch(1) [VERIFIED]',
        'No matching calls.\nExpected: repo.fetch(any) called(0)\n  Actual: no calls',
        'Bad state: There is already a verification in progress.',
        "Expected: <Instance of 'Deck'>\n  Actual: <Instance of 'Deck'>\n",
        'A SemanticsHandle was active at the end of the test.',
        'The value of a foundation debug variable was changed by the test.',
        'Bad state: Stream has already been listened to.',
        'TimeoutException after 0:00:30.000000: tearDownAll did not complete',
        'Bad state: Type DeckBloc is already registered inside GetIt.',
        "  error • The getter 'title' isn't defined for the type 'Deck' • test/deck_test.dart:14:7 • undefined_getter",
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

    test('an analyzer error in a lib file is not harness', () {
      expect(
        failureKind(
          "  error • The getter 'title' isn't defined for the type 'Deck' • lib/deck.dart:14:7 • undefined_getter",
        ),
        isNot(FailureKind.harness),
      );
    });

    test('a real product failure is not harness', () {
      expect(
        failureKind(
          'Expected: <Deck(title: Algebra)>\n  Actual: <Deck(title: Physics)>\n',
        ),
        FailureKind.assertion,
      );
    });

    test('expected and actual that only share a prefix are not harness', () {
      expect(
        failureKind('Expected: <Deck 1>\n  Actual: <Deck 10>\n'),
        FailureKind.assertion,
      );
    });
  });

  group('isTestSide (green routing)', () {
    const List<String> strict = <String>[
      'Bad state: A test tried to use `any` on a parameter of type `Deck`, but registerFallbackValue was not previously called.',
      'No matching calls.\nAll calls:\n  repo.fetch(1) [VERIFIED]',
      'No matching calls.\nExpected: repo.fetch(any) called(0)\n  Actual: no calls',
      'Bad state: There is already a verification in progress.',
      "Expected: <Instance of 'Deck'>\n  Actual: <Instance of 'Deck'>\n",
      'Expected: <Deck\n  title: Algebra>\n  Actual: <Deck\n  title: Algebra>\n',
      'pumpAndSettle timed out',
      'A SemanticsHandle was active at the end of the test.',
      'The value of a foundation debug variable was changed by the test.',
      'Bad state: Stream has already been listened to.',
      'Bad state: GetIt: Object/factory with type FetchDeck is not registered inside GetIt.',
      'Bad state: Type DeckBloc is already registered inside GetIt.',
      "  error • The getter 'title' isn't defined for the type 'Deck' • test/deck_test.dart:14:7 • undefined_getter",
    ];

    const List<String> ambiguous = <String>[
      'Null check operator used on a null value',
      'Null check operator used on a null value\nDeckTheme.of  ThemeExtension<DeckTheme> was null',
      "type 'Null' is not a subtype of type 'Future<Either<Failure, Deck>>'",
      "LateInitializationError: Local 'bloc' has not been initialized.",
      'TimeoutException after 0:00:30.000000: Future not completed',
      'TimeoutException after 0:00:30.000000: tearDownAll did not complete',
      'TimeoutException after 0:00:30.000000: tearDown did not complete',
      'Test timed out after 60 seconds.',
      'No Material widget found.\nScaffold requires a Material ancestor.',
      'MediaQuery.of() called with a context that does not contain a MediaQuery. No MediaQuery ancestor could be found',
      'ProviderNotFoundException: Error: Could not find the correct Provider',
    ];

    for (final String message in strict) {
      test(
        'a test-side signature is test-side: ${message.split('\n').first}',
        () {
          expect(isTestSide(message), isTrue);
        },
      );
    }

    for (final String message in ambiguous) {
      test(
        'an ambiguous harness hint is not test-side: ${message.split('\n').first}',
        () {
          expect(isTestSide(message), isFalse);
          expect(
            harnessHint(message),
            isNotNull,
            reason: 'still a red-gate hint',
          );
        },
      );
    }

    test('a product TimeoutException is not test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:30.000000: Future not completed',
        ),
        isFalse,
      );
    });

    test('a verifyNever or called(0) outside a No matching calls block is not '
        'test-side', () {
      expect(
        isTestSide(
          'Expected: repo.fetch(any) called(0)\n  Actual: repo.fetch(1) was called 1 time',
        ),
        isFalse,
      );
    });

    test('a multi-line identical Expected and Actual is test-side', () {
      expect(
        isTestSide(
          'Expected: <Deck(\n  title: Algebra)>\n  Actual: <Deck(\n  title: Algebra)>\n',
        ),
        isTrue,
      );
    });

    test('a multi-line differing Expected and Actual is not test-side', () {
      expect(
        isTestSide(
          'Expected: <Deck(\n  title: Algebra)>\n  Actual: <Deck(\n  title: Physics)>\n',
        ),
        isFalse,
      );
    });

    test('a stub is not test-side', () {
      expect(isTestSide('UnimplementedError: tdd-stub'), isFalse);
    });

    test('a multi-line teardown timeout whose frame names runTearDowns is '
        'test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:05.000000: Future not completed\n'
          'package:test_api/src/backend/invoker.dart 296:30  Invoker.runTearDowns.<fn>',
        ),
        isTrue,
      );
    });

    test('a multi-line timeout with a later frame mentioning tearDown is '
        'test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:05.000000: Future not completed\n'
          'test/foo_test.dart 12:5  main.<fn>.tearDown',
        ),
        isTrue,
      );
    });

    test(
      'a body timeout whose later frame is addTearDown is not test-side',
      () {
        expect(
          isTestSide(
            'TimeoutException after 0:00:05.000000: Future not completed\n'
            'package:test_api/src/backend/invoker.dart 250:3  Invoker.addTearDown\n'
            'test/foo_test.dart 20:3  main.<fn>',
          ),
          isFalse,
        );
      },
    );

    test('a body timeout that only mentions tearDown in its message is not '
        'test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:05.000000: waiting for tearDown signal',
        ),
        isFalse,
      );
    });

    test('(guard) a body timeout with no teardown frame stays ambiguous', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.\n'
          'test/foo_test.dart 20:3  main.<fn>',
        ),
        isFalse,
      );
    });

    test(
      'an analyzer error in a package lib/src/test file is not test-side',
      () {
        expect(
          isTestSide(
            "  error • Undefined name 'x' • packages/foo/lib/src/test/x.dart:3:1 • undefined_identifier",
          ),
          isFalse,
        );
      },
    );

    test('an analyzer error in a bare lib/src/test file is not test-side', () {
      expect(
        isTestSide(
          "  error • Undefined name 'x' • lib/src/test/x.dart:3:1 • undefined_identifier",
        ),
        isFalse,
      );
    });

    test('a teardown timeout whose only teardown-looking frame is in lib/ is '
        'not test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:05.000000: Future not completed\n'
          'packages/foo/lib/src/session.dart 40:5  Session.tearDown',
        ),
        isFalse,
      );
    });

    test('a teardown timeout with a runTearDowns frame is test-side', () {
      expect(
        isTestSide(
          'TimeoutException after 0:00:05.000000: Future not completed\n'
          'package:test_api/src/backend/invoker.dart 296:30  Invoker.runTearDowns',
        ),
        isTrue,
      );
    });
  });

  group('isTestSideLoadError (load routing)', () {
    test('an analyzer error in a test/ file is test-side', () {
      expect(
        isTestSideLoadError(
          "error • Undefined name 'x' • test/x_test.dart:3:1 • undefined_identifier",
        ),
        isTrue,
      );
    });

    test('an analyzer error in a package test/ file is test-side', () {
      expect(
        isTestSideLoadError(
          "error • Undefined name 'x' • packages/foo/test/x_test.dart:3:1 • undefined_identifier",
        ),
        isTrue,
      );
    });

    test('an analyzer error in a bare lib/src/test file is not test-side', () {
      expect(
        isTestSideLoadError(
          "error • Undefined name 'x' • lib/src/test/x.dart:3:1 • undefined_identifier",
        ),
        isFalse,
      );
    });

    test(
      'an analyzer error in a package lib/src/test file is not test-side',
      () {
        expect(
          isTestSideLoadError(
            "error • Undefined name 'x' • packages/foo/lib/src/test/x.dart:3:1 • undefined_identifier",
          ),
          isFalse,
        );
      },
    );
  });

  group('isTestSideCase (case routing)', () {
    TestOutcome outcome(String name, List<String> errors) =>
        TestOutcome(name, 'test/foo_test.dart')
          ..result = 'failure'
          ..errors.addAll(errors);

    test('a case whose errors are all test-side is test-side', () {
      expect(
        isTestSideCase(
          outcome('answers 42', <String>[
            'Bad state: GetIt: Object/factory with type FetchDeck is not registered inside GetIt.',
            'Stream has already been listened to.',
          ]),
        ),
        isTrue,
      );
    });

    test('a tearDownAll case whose TimeoutException has a runTearDowns frame '
        'is test-side', () {
      const String timeout =
          'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.\n'
          'package:test_api/src/backend/invoker.dart 296:30  Invoker.runTearDowns.<fn>';
      expect(
        isTestSideCase(outcome('(tearDownAll)', <String>[timeout])),
        isTrue,
      );
    });

    test('a tearDownAll case with only a bare TimeoutException is not '
        'test-side', () {
      expect(
        isTestSideCase(
          outcome('(tearDownAll)', <String>[
            'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.',
          ]),
        ),
        isFalse,
      );
    });

    test('a case with no errors is not test-side', () {
      expect(isTestSideCase(outcome('answers 42', <String>[])), isFalse);
    });

    test(
      'a tearDownAll case with a plain assertion error is not test-side',
      () {
        expect(
          isTestSideCase(
            outcome('(tearDownAll)', <String>[
              'Expected: <1>\n  Actual: <2>\n',
            ]),
          ),
          isFalse,
        );
      },
    );

    test(
      'a normal case with a bare body TimeoutException is not test-side',
      () {
        expect(
          isTestSideCase(
            outcome('answers 42', <String>[
              'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.',
            ]),
          ),
          isFalse,
        );
      },
    );
  });
}
