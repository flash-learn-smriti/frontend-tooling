import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

const _stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;
  late FakeGitHub github;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
    github = FakeGitHub();
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  Future<int> run() {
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
            'claim': 'the spec is wrong',
            'spec_quote': 'q',
          },
        });
      }
      if (spec.role == 'arbiter') {
        return result(spec, {
          'verdict': 'spec_wrong',
          'authority': 'D1',
          'reasoning': 'the Do bullet is wrong',
          'instructions': 'fix the expectation',
        });
      }
      if (spec.role == 'plan-amender') {
        return result(spec, {
          'status': 'amended',
          'summary': 'Reword the Do bullet.',
          'edits': [
            {
              'path': _stepPath,
              'content': f.ws
                  .read(_stepPath)
                  .replaceFirst('- A thing.', '- Another thing.'),
            },
          ],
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
    return chainRun(
      f,
      paths,
      runner: runner,
      gates: FakeGates(),
      gh: github,
    ).run();
  }

  test('a spec_wrong ruling with a valid amendment commits amend, red-fix and '
      'green, the chain finishes, and the amended step file and issue are posted '
      '(A2, A3, A4)', () async {
    final code = await run();
    expect(code, 0);
    final phases = [
      for (final c in await chainCommits(f))
        if (c.step == '01-01') c.phase,
    ];
    expect(phases.take(4), ['red', 'amend', 'red-fix', 'green']);
    expect(phases.skip(4), containsAll(['polish', 'done']));
    final committed = await f.git(['show', 'HEAD:$_stepPath']);
    expect(committed, contains('- Another thing.'));
    expect(committed, isNot(contains('- A thing.')));
    expect([
      for (final i in github.issues.values) i.title,
    ], contains(contains('Spec amended in')));
  });
}
