import 'dart:convert';

import 'package:agentctl/src/flutter_tests.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_recording_shell.dart';

String _events(List<Map<String, Object?>> events) =>
    events.map(jsonEncode).join('\n');

void main() {
  test('parses outcomes, hides passing load tests, keeps errors', () {
    final run = TestRun.parse(
      ProcResult(
        1,
        _events([
          {
            'type': 'suite',
            'suite': {'id': 0, 'path': '/r/p/test/a_test.dart'},
          },
          {
            'type': 'testStart',
            'test': {
              'id': 1,
              'name': 'loading /r/p/test/a_test.dart',
              'suiteID': 0,
            },
          },
          {
            'type': 'testDone',
            'testID': 1,
            'result': 'success',
            'hidden': true,
          },
          {
            'type': 'testStart',
            'test': {'id': 2, 'name': 'Search returns titles', 'suiteID': 0},
          },
          {
            'type': 'error',
            'testID': 2,
            'error': 'UnimplementedError: tdd-stub',
          },
          {'type': 'testDone', 'testID': 2, 'result': 'error', 'hidden': false},
          {
            'type': 'testStart',
            'test': {'id': 3, 'name': 'Search is empty', 'suiteID': 0},
          },
          {
            'type': 'testDone',
            'testID': 3,
            'result': 'success',
            'hidden': false,
          },
          {
            'type': 'testStart',
            'test': {'id': 4, 'name': '(setUpAll)', 'suiteID': 0},
          },
          {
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
    expect(run.tests.map((t) => t.name), [
      'Search returns titles',
      'Search is empty',
    ]);
    expect(run.failing.single.errors.single, contains('tdd-stub'));
    expect(run.failing.single.file, '/r/p/test/a_test.dart');
    expect(run.allPassed, isFalse);
  });

  test('a suite that fails to load is a compile error', () {
    final run = TestRun.parse(
      ProcResult(
        1,
        _events([
          {
            'type': 'testStart',
            'test': {'id': 1, 'name': 'loading test/a_test.dart', 'suiteID': 0},
          },
          {
            'type': 'error',
            'testID': 1,
            'error': "Error: Method not found: 'searchCards'.",
          },
          {'type': 'testDone', 'testID': 1, 'result': 'error', 'hidden': false},
        ]),
        '',
      ),
    );
    expect(run.compiled, isFalse);
    expect(run.loadErrors.single, contains('searchCards'));
  });

  test('a case named "loading …" is a test, not a load error', () {
    final run = TestRun.parse(
      ProcResult(
        1,
        _events([
          {
            'type': 'testStart',
            'test': {
              'id': 1,
              'name': 'loading swaps to the options in one frame',
              'suiteID': 0,
            },
          },
          {'type': 'error', 'testID': 1, 'error': 'Expected: false'},
          {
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
    final t = TestOutcome('SearchCards returns titles', 'f');
    expect(t.matches('returns titles'), isTrue);
    expect(t.matches('SearchCards returns titles'), isTrue);
    expect(t.matches('itles'), isFalse);
  });

  test('runs with CI=false so the Linux goldens are checked too', () async {
    final shell = RecordingShell();
    await runFlutterTests(Workspace('/ws', shell), 'packages/x');
    expect(shell.calls.single.$1, 'flutter');
    expect(shell.envs.single, {'CI': 'false'});
  });

  test(
    'a widget test keeps the framework\'s exception report as its error',
    () {
      final run = TestRun.parse(
        ProcResult(
          1,
          _events([
            {
              'type': 'suite',
              'suite': {'id': 0, 'path': '/r/p/test/a_test.dart'},
            },
            {
              'type': 'testStart',
              'test': {'id': 1, 'name': 'opens the sheet', 'suiteID': 0},
            },
            {'type': 'print', 'testID': 1, 'message': 'Error while creating X'},
            {
              'type': 'print',
              'testID': 1,
              'message':
                  '══╡ EXCEPTION CAUGHT BY WIDGETS LIBRARY ╞═══\n'
                  'The following StateError was thrown building Dialog:\n'
                  'Bad state: GetIt: Object/factory with type DeckDao is not '
                  'registered inside GetIt.',
            },
            {
              'type': 'error',
              'testID': 1,
              'error':
                  'Test failed. See exception logs above.\n'
                  'The test description was: opens the sheet',
            },
            {
              'type': 'testDone',
              'testID': 1,
              'result': 'error',
              'hidden': false,
            },
          ]),
          '',
        ),
      );
      final errors = run.failing.single.errors;
      expect(errors, hasLength(2), reason: 'other prints are not errors');
      expect(errors.first, contains('is not registered inside GetIt'));
      expect(failureKind(errors.first), FailureKind.harness);
      expect(errors.last, startsWith('Test failed.'));
    },
  );

  group('failureKind', () {
    // Messages as the runner printed them in halt comments and lessons.
    const fixtures = <FailureKind, List<String>>{
      FailureKind.stub: [
        "UnimplementedError: tdd-stub\npackage:demo/demo.dart 3:3 answer",
      ],
      FailureKind.assertion: [
        "Expected: <42>\n  Actual: <0>\n",
        'Expected: a list with length <2>\n  Actual: []\n   Which: has length 0',
        'No matching calls (actual calls: ...)',
        'The expected call was not called: repo.fetch()',
        "TestFailure: Expected exactly one match",
      ],
      FailureKind.harness: [
        'Bad state: A test tried to use `any` or `captureAny` on a parameter '
            'of type `Deck`, but registerFallbackValue was not called to '
            'register a fallback value for `Deck`.',
        "MissingStubError: 'fetch'\nNo stub was found which matches the arguments",
        "type 'Null' is not a subtype of type 'Future<Either<Failure, Deck>>'",
        'Bad state: GetIt: Object/factory with type FetchDeck is not '
            'registered inside GetIt.',
        'No MaterialLocalizations found.\nBadge widgets require '
            'MaterialLocalizations to be provided by a Localizations widget.',
        'No Localizations widget found.',
        'No Material widget found.',
        'No Directionality widget found.',
        'MediaQuery.of() called with a context that does not contain a '
            'MediaQuery. No MediaQuery ancestor could be found',
        'Null check operator used on a null value\n'
            'DeckTheme.of  ThemeExtension<DeckTheme> was null',
        'Null check operator used on a null value',
        'ProviderNotFoundException: Error: Could not find the correct Provider',
        'BlocProvider.of() called with a context that does not contain a '
            'DeckBloc.',
        'pumpAndSettle timed out',
        'Test timed out after 60 seconds.',
        'TimeoutException after 0:00:30.000000: Test timed out',
        'A Timer is still pending even after the widget tree was disposed.',
        "LateInitializationError: Local 'bloc' has not been initialized.",
      ],
      FailureKind.unknown: [
        '',
        'RangeError (index): Invalid value: Only valid value is 0: 3',
        'FormatException: Unexpected character',
      ],
    };

    for (final MapEntry(key: kind, value: messages) in fixtures.entries) {
      for (final message in messages) {
        test('${kind.name}: ${message.split('\n').first}', () {
          expect(failureKind(message), kind);
        });
      }
    }

    test('a stub that also mentions a harness phrase is a stub', () {
      expect(
        failureKind(
          "UnimplementedError: tdd-stub (No MaterialLocalizations found)",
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
