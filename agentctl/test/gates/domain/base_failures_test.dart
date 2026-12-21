import 'package:agentctl/src/gates/domain/base_failures.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:test/test.dart';

TestOutcome _outcome(String name, String file, String result) =>
    TestOutcome(name, file)..result = result;

TestRun _run(
  List<TestOutcome> tests, {
  List<String> loadErrors = const <String>[],
}) => TestRun(1, tests, loadErrors, '');

const String _kDir = 'packages/demo';
const String _kFile = '/w/packages/demo/test/a_test.dart';

List<String> _names(Map<String, List<TestOutcome>> r, String dir) => <String>[
  for (final TestOutcome t in r[dir] ?? <TestOutcome>[]) '${t.name}@${t.file}',
];

void main() {
  test('a test failing now and at base by name and file predates the chain '
      '(A26)', () {
    final Map<String, List<TestOutcome>> result = predatingFailures(
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', _kFile, 'failure')]),
      },
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', _kFile, 'error')]),
      },
    );

    expect(_names(result, _kDir), <String>['a@$_kFile']);
  });

  test('a test that passes at base does not predate the chain (A26)', () {
    final Map<String, List<TestOutcome>> result = predatingFailures(
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[
          _outcome('a', _kFile, 'failure'),
          _outcome('b', _kFile, 'failure'),
        ]),
      },
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[
          _outcome('a', _kFile, 'success'),
          _outcome('b', _kFile, 'failure'),
        ]),
      },
    );

    expect(_names(result, _kDir), <String>['b@$_kFile']);
  });

  test('a test of the same name in another file does not predate the chain '
      '(A26)', () {
    const String other = '/w/packages/demo/test/b_test.dart';
    final Map<String, List<TestOutcome>> result = predatingFailures(
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', _kFile, 'failure')]),
      },
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', other, 'failure')]),
      },
    );

    expect(result, isEmpty);
  });

  test("files compare below the package dir, whatever the worktree's root "
      '(A26)', () {
    const String baseFile =
        '/state/gate-cache/base-02/packages/demo/test/a_test.dart';
    final Map<String, List<TestOutcome>> result = predatingFailures(
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', _kFile, 'failure')]),
      },
      <String, TestRun>{
        _kDir: _run(<TestOutcome>[_outcome('a', baseFile, 'failure')]),
      },
    );

    expect(_names(result, _kDir), <String>['a@$_kFile']);
  });

  test('a package whose base run did not compile, or that has none, has no '
      'predating test (A26)', () {
    final TestRun failing = _run(<TestOutcome>[
      _outcome('a', _kFile, 'failure'),
    ]);
    final Map<String, List<TestOutcome>> result = predatingFailures(
      <String, TestRun>{_kDir: failing, 'packages/other': failing},
      <String, TestRun>{
        _kDir: _run(
          <TestOutcome>[_outcome('a', _kFile, 'failure')],
          loadErrors: <String>['test/a_test.dart'],
        ),
      },
    );

    expect(result, isEmpty);
  });
}
