import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/gates/presentation/test_snapshots.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kActions = 'packages/demo/integration_test/harness/actions.dart';
const String _kIntegration = 'packages/demo/integration_test/a_test.dart';
const String _kUnit = 'packages/demo/test/b_test.dart';
const List<String> _kDirs = <String>['packages/demo'];

const String _kWithExpect = 'void act() {\n  expect(1, 1);\n}\n';
const String _kWithoutExpect = 'void act() {}\n';
const String _kCaseSource =
    "void main() {\n  test('a case', () {\n    expect(1, 1);\n  });\n}\n";

Future<Fixture> _committed() async {
  final Fixture f = await Fixture.create();
  f
    ..write(_kActions, _kWithExpect)
    ..write(_kIntegration, _kCaseSource)
    ..write(_kUnit, _kCaseSource);
  await f.git(<String>['add', '.']);
  await f.git(<String>['commit', '-q', '-m', 'red']);
  return f;
}

void main() {
  late Fixture f;

  tearDown(() => f.dispose());

  test('snapshotAt lists the .dart files under integration_test at a commit '
      '(A10)', () async {
    f = await _committed();

    final Map<String, Object?> snap = await snapshotAt(
      gitFor(f.ws),
      'HEAD',
      _kDirs,
    );

    expect(
      snap.keys.toList(),
      orderedEquals(<String>[_kIntegration, _kActions, _kUnit]),
    );
    expect((snap[_kActions]! as Map<String, Object?>)['assertions'], 1);
  });

  test('snapshotNow reads the .dart files under integration_test in the '
      'worktree (A10)', () async {
    f = await _committed();

    final Map<String, Object?> snap = snapshotNow(f.ws, _kDirs);

    // lint-allow: smriti/unordered-matchers — worktree listing order is filesystem-defined and not part of the snapshot contract
    expect(snap.keys, containsAll(<dynamic>[_kActions, _kIntegration]));
    expect((snap[_kActions]! as Map<String, Object?>)['assertions'], 1);
  });

  test('an integration file that lost an expect after red is named by '
      'snapshotRegressions (A10)', () async {
    f = await _committed();
    final Map<String, Object?> before = await snapshotAt(
      gitFor(f.ws),
      'HEAD',
      _kDirs,
    );
    f.write(_kActions, _kWithoutExpect);

    final List<String> out = snapshotRegressions(
      before,
      snapshotNow(f.ws, _kDirs),
    );

    expect(out, hasLength(1));
    expect(out.single, contains(_kActions));
    expect(out.single, contains('assertions dropped 1 → 0'));
  });

  test('generated files stay out of both snapshots while hand-written siblings '
      'are in (A10)', () async {
    f = await _committed();
    const String generated = 'packages/demo/integration_test/a_test.g.dart';
    const String freezed = 'packages/demo/integration_test/model.freezed.dart';
    f
      ..write(generated, _kCaseSource)
      ..write(freezed, _kCaseSource);
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'generated']);

    final Map<String, Object?> at = await snapshotAt(
      gitFor(f.ws),
      'HEAD',
      _kDirs,
    );
    final Map<String, Object?> now = snapshotNow(f.ws, _kDirs);

    for (final Map<String, Object?> snap in <Map<String, Object?>>[at, now]) {
      expect(snap.keys, contains(_kIntegration));
      expect(snap.keys, isNot(contains(generated)));
      expect(snap.keys, isNot(contains(freezed)));
    }
  });

  test('snapshotAt still lists the .dart files under test', () async {
    f = await _committed();

    final Map<String, Object?> snap = await snapshotAt(
      gitFor(f.ws),
      'HEAD',
      _kDirs,
    );

    expect(snap.keys, contains(_kUnit));
  });
}
