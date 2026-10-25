import 'dart:io';

import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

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

  test('a test dispute ruled test_wrong commits a red-fix before green and '
      'the chain finishes (A22)', () async {
    var disputed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'implementer' && !disputed) {
        disputed = true;
        return result(spec, {
          'status': 'test_dispute',
          'summary': '',
          'notes': '',
          'dispute': {
            'test_file': 't',
            'case': 'c',
            'claim': 'wrong',
            'spec_quote': 'q',
          },
        });
      }
      if (spec.role == 'arbiter') {
        return result(spec, {
          'verdict': 'test_wrong',
          'authority': 'D1',
          'reasoning': 'r',
          'instructions': 'fix the expectation',
        });
      }
      if (spec.role == 'test-writer' && spec.env['AGENT_PHASE'] == 'red-fix') {
        f.write(
          'packages/demo/test/answer_01_01_test.dart',
          'void main() {} // fixed\n',
        );
        return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
      }
      return defaultAgent(f, spec);
    });
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: FakeGates(),
      gh: FakeGitHub(),
    ).run();
    expect(code, 0);
    final commits = await chainCommits(f);
    final phases = [
      for (final c in commits)
        if (c.step == '01-01') c.phase,
    ];
    expect(phases.take(3), ['red', 'red-fix', 'green']);
  });
}
