import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

const String _kStepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';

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
    bool disputed = false;
    final FakeRunner runner = FakeRunner((AgentSpec spec) {
      if (spec.role == 'implementer' && !disputed) {
        disputed = true;
        return result(spec, <String, Object?>{
          'status': 'test_dispute',
          'summary': '',
          'notes': '',
          'dispute': <String, String>{
            'test_file': 't',
            'case': 'c',
            'claim': 'the spec is wrong',
            'spec_quote': 'q',
          },
        });
      }
      if (spec.role == 'arbiter') {
        return result(spec, <String, Object?>{
          'verdict': 'spec_wrong',
          'authority': 'D1',
          'reasoning': 'the Do bullet is wrong',
          'instructions': 'fix the expectation',
        });
      }
      if (spec.role == 'plan-amender') {
        return result(spec, <String, Object?>{
          'status': 'amended',
          'summary': 'Reword the Do bullet.',
          'edits': <Map<String, String>>[
            <String, String>{
              'path': _kStepPath,
              'content': f.ws
                  .read(_kStepPath)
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
        return result(spec, <String, Object?>{
          'status': 'done',
          'summary': '',
          'notes': '',
        });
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

  test('a valid spec_wrong amendment commits, chain finishes, amended step and issue posted (A2, A3, A4)', () async {
    final int code = await run();
    expect(code, 0);
    final List<String?> phases = <String?>[
      for (final TrailerCommit c in await chainCommits(f))
        if (c.step == '01-01') c.phase,
    ];
    expect(phases.take(4), <String>['red', 'amend', 'red-fix', 'green']);
    expect(phases.skip(4), orderedEquals(<String>['polish', 'done']));
    final String committed = await f.git(<String>['show', 'HEAD:$_kStepPath']);
    expect(committed, contains('- Another thing.'));
    expect(committed, isNot(contains('- A thing.')));
    expect(<String>[
      for (final Issue i in github.issues.values) i.title,
    ], contains(contains('Spec amended in')));
  });
}
