import 'dart:io';

import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('polish', () {
    test(
      'a clean step runs one polish gate invocation, which verifies',
      () async {
        final gates = FakeGates();
        final code = await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
        ).run();

        expect(code, 0);
        expect(gates.calls.where((c) => c.startsWith('polish ')), [
          'polish topic 01-01 --then-verify',
          'polish topic 01-02 --then-verify',
        ]);
      },
    );

    test('a step with diagnostics gets the lint-fixer, then the separate '
        '--verify', () async {
      final gates = FakeGates()..script['polish'] = [false];
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();

      expect(code, 0);
      expect(runner.calls.where((s) => s.role == 'lint-fixer'), hasLength(1));
      expect(gates.calls.where((c) => c.startsWith('polish topic 01-01')), [
        'polish topic 01-01 --then-verify',
        'polish topic 01-01 --verify',
      ]);
    });
  });
}
