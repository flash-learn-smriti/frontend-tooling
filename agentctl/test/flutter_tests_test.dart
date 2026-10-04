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
}
