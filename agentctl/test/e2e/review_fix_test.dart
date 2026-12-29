import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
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
      files: const IoFileStore(),
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  test('a confirmed review finding is posted, fixed in one review-fix commit, '
      'gate reruns, PR ready (A21)', () async {
    bool reviewed = false;
    final FakeRunner runner = FakeRunner((AgentSpec spec) {
      if (spec.role == 'quality-reviewer' && !reviewed) {
        reviewed = true;
        return result(spec, <String, Object?>{
          'findings': <Map<String, Object>>[
            <String, Object>{
              'title': 'off by one',
              'file': 'packages/demo/lib/demo.dart',
              'line': 1,
              'category': 'correctness',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': '',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') {
        return verdicts(spec);
      }
      return defaultAgent(f, spec);
    });
    final FakeGitHub github = FakeGitHub();
    final FakeGates gates = FakeGates();
    expect(
      await chainRun(f, paths, runner: runner, gates: gates, gh: github).run(),
      0,
    );
    expect(
      runner.calls.where((AgentSpec s) => s.role == 'fixer'),
      hasLength(1),
    );
    expect(
      <String?>[
        for (final TrailerCommit c in await chainCommits(f))
          if (c.phase == 'review-fix') c.finding,
      ],
      <String>['Q1'],
    );
    expect(
      gates.calls.where((String c) => c.startsWith('chain-gate ')),
      hasLength(2),
    );
    expect(github.events, contains('review 1'));
    expect(github.events, contains('ready 1'));
  });
}
