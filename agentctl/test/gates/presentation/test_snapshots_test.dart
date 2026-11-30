import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/gates/presentation/test_snapshots.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const _actions = 'packages/demo/integration_test/harness/actions.dart';
const _integration = 'packages/demo/integration_test/a_test.dart';
const _unit = 'packages/demo/test/b_test.dart';
const _dirs = ['packages/demo'];

const _withExpect = "void act() {\n  expect(1, 1);\n}\n";
const _withoutExpect = 'void act() {}\n';
const _caseSource =
    "void main() {\n  test('a case', () {\n    expect(1, 1);\n  });\n}\n";

Future<Fixture> _committed() async {
  final f = await Fixture.create();
  f.write(_actions, _withExpect);
  f.write(_integration, _caseSource);
  f.write(_unit, _caseSource);
  await f.git(['add', '.']);
  await f.git(['commit', '-q', '-m', 'red']);
  return f;
}

void main() {
  late Fixture f;

  tearDown(() => f.dispose());

  test('snapshotAt lists the .dart files under integration_test at a commit '
      '(A10)', () async {
    f = await _committed();

    final snap = await snapshotAt(gitFor(f.ws), 'HEAD', _dirs);

    expect(snap.keys, containsAll([_actions, _integration]));
    expect((snap[_actions]! as Map)['assertions'], 1);
  });

  test('snapshotNow reads the .dart files under integration_test in the '
      'worktree (A10)', () async {
    f = await _committed();

    final snap = snapshotNow(f.ws, _dirs);

    expect(snap.keys, containsAll([_actions, _integration]));
    expect((snap[_actions]! as Map)['assertions'], 1);
  });

  test('an integration file that lost an expect after red is named by '
      'snapshotRegressions (A10)', () async {
    f = await _committed();
    final before = await snapshotAt(gitFor(f.ws), 'HEAD', _dirs);
    f.write(_actions, _withoutExpect);

    final out = snapshotRegressions(before, snapshotNow(f.ws, _dirs));

    expect(out, hasLength(1));
    expect(out.single, contains(_actions));
    expect(out.single, contains('assertions dropped 1 → 0'));
  });

  test('generated files under integration_test stay out of both snapshots '
      'while their hand-written siblings are in', () async {
    f = await _committed();
    const generated = 'packages/demo/integration_test/a_test.g.dart';
    const freezed = 'packages/demo/integration_test/model.freezed.dart';
    f.write(generated, _caseSource);
    f.write(freezed, _caseSource);
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'generated']);

    final at = await snapshotAt(gitFor(f.ws), 'HEAD', _dirs);
    final now = snapshotNow(f.ws, _dirs);

    for (final snap in [at, now]) {
      expect(snap.keys, contains(_integration));
      expect(snap.keys, isNot(contains(generated)));
      expect(snap.keys, isNot(contains(freezed)));
    }
  });

  test('snapshotAt still lists the .dart files under test', () async {
    f = await _committed();

    final snap = await snapshotAt(gitFor(f.ws), 'HEAD', _dirs);

    expect(snap.keys, contains(_unit));
  });
}
