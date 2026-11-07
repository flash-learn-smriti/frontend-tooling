import 'package:agentctl/src/gates/domain/base_failures.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:test/test.dart';

TestOutcome _outcome(String name, String file, String result) =>
    TestOutcome(name, file)..result = result;

TestRun _run(List<TestOutcome> tests, {List<String> loadErrors = const []}) =>
    TestRun(1, tests, loadErrors, '');

const _dir = 'packages/demo';
const _file = '/w/packages/demo/test/a_test.dart';

List<String> _names(Map<String, List<TestOutcome>> r, String dir) => [
  for (final t in r[dir] ?? <TestOutcome>[]) '${t.name}@${t.file}',
];

void main() {
  test('a test failing now and at base by name and file predates the chain '
      '(A26)', () {
    final result = predatingFailures(
      {
        _dir: _run([_outcome('a', _file, 'failure')]),
      },
      {
        _dir: _run([_outcome('a', _file, 'error')]),
      },
    );

    expect(_names(result, _dir), ['a@$_file']);
  });

  test('a test that passes at base does not predate the chain (A26)', () {
    final result = predatingFailures(
      {
        _dir: _run([
          _outcome('a', _file, 'failure'),
          _outcome('b', _file, 'failure'),
        ]),
      },
      {
        _dir: _run([
          _outcome('a', _file, 'success'),
          _outcome('b', _file, 'failure'),
        ]),
      },
    );

    expect(_names(result, _dir), ['b@$_file']);
  });

  test('a test of the same name in another file does not predate the chain '
      '(A26)', () {
    const other = '/w/packages/demo/test/b_test.dart';
    final result = predatingFailures(
      {
        _dir: _run([_outcome('a', _file, 'failure')]),
      },
      {
        _dir: _run([_outcome('a', other, 'failure')]),
      },
    );

    expect(result, isEmpty);
  });

  test("files compare below the package dir, whatever the worktree's root "
      '(A26)', () {
    const baseFile = '/state/gate-cache/base-02/packages/demo/test/a_test.dart';
    final result = predatingFailures(
      {
        _dir: _run([_outcome('a', _file, 'failure')]),
      },
      {
        _dir: _run([_outcome('a', baseFile, 'failure')]),
      },
    );

    expect(_names(result, _dir), ['a@$_file']);
  });

  test('a package whose base run did not compile, or that has none, has no '
      'predating test (A26)', () {
    final failing = _run([_outcome('a', _file, 'failure')]);
    final result = predatingFailures(
      {_dir: failing, 'packages/other': failing},
      {
        _dir: _run(
          [_outcome('a', _file, 'failure')],
          loadErrors: ['test/a_test.dart'],
        ),
      },
    );

    expect(result, isEmpty);
  });
}
