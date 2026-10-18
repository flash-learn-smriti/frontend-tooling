import 'dart:io';

import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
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

  group('the spec review', () {
    test('runs once per step with its diff inlined, skipping characterize '
        'steps', () async {
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-02', tdd: 'characterize', stubs: ''),
      );
      await f.git(['commit', '-qam', 'characterize 01-02']);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      final reviews = runner.calls.where((s) => s.role == 'spec-reviewer');
      expect(reviews.map((s) => s.env['AGENT_KEY']), ['review/spec/01-01']);
      final brief = reviews.single.prompt;
      expect(brief, contains('title: Step 01-01'));
      expect(brief, contains('+// 01-01/green'));
      expect(brief, isNot(contains('title: Step 01-02')));
    });

    test('resumes at the step whose review halted', () async {
      var failed = false;
      final runner = FakeRunner((spec) {
        if (spec.env['AGENT_KEY'] == 'review/spec/01-02' && !failed) {
          failed = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            subtype: 'error_max_turns',
            usage: const Usage(input: 1, output: 1),
            costUsd: 0,
            turns: 1,
          );
        }
        if (spec.env['AGENT_KEY'] == 'review/spec/01-01') {
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'convention',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refuteAll: true);
        }
        return defaultAgent(f, spec);
      });
      ChainRun run({bool retry = false}) => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        retry: retry,
      );
      expect(await run().run(), 1);
      // The halt was a flake no file records: nothing changed, so RETRY.
      runner.calls.clear();
      expect(await run(retry: true).run(), 0);
      expect(
        [
          for (final s in runner.calls)
            if (s.role == 'spec-reviewer' || s.role == 'skeptic')
              s.env['AGENT_KEY'],
        ],
        ['review/spec/01-02', 'review/spec/01-01-skeptic'],
      );
    });
  });

  test('the quality review has the chain diff inlined', () async {
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    final brief = runner.calls
        .singleWhere((s) => s.role == 'quality-reviewer')
        .prompt;
    expect(brief, contains('+// 01-01/green'));
    expect(brief, contains('+// 01-02/green'));
  });

  test('a human commit on a halted review finding resolves it', () async {
    // A fixer that writes a protected path is a halt no deferral covers.
    var misbehave = true;
    final runner = FakeRunner((spec) {
      if (spec.role == 'spec-reviewer') {
        return result(spec, {
          'findings': [
            {
              'title': 'weak test',
              'file': 'packages/demo/lib/demo.dart',
              'line': 1,
              'category': 'correctness',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': 'A1',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') {
        return verdicts(spec);
      }
      if (spec.role == 'fixer' && misbehave) {
        f.write('docs/oops.md', 'x\n');
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      1,
    );
    misbehave = false;
    f.delete('docs/oops.md');
    f.write('packages/demo/test/demo_test.dart', 'void main() {}\n');
    await f.git(['add', '-A']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\n'
          'Agent-Step: review/spec/S1\nAgent-Phase: human',
    ]);
    runner.calls.clear();
    gates.calls.clear();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(
      runner.calls.where(
        (s) => '${s.env['AGENT_KEY']}'.startsWith('review/spec/S1'),
      ),
      isEmpty,
      reason: 'the operator resolved S1, so no fix agent ran',
    );
    expect(
      gates.calls,
      contains(startsWith('chain-gate topic 01')),
      reason: 'the post-review chain gate still verifies the hand fix',
    );
  });
}
