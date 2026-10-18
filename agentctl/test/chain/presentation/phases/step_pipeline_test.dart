import 'dart:io';

import 'package:agentctl/src/commands/green.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/step_context.dart';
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

  group('a refactor step', () {
    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'tdd': 'refactor',
            'tests': '',
            'stubs': '',
            'verify': '["true"]',
          },
        ),
      );
      await f.git(['commit', '-qam', 'refactor']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    List<AgentSpec> calls(FakeRunner r, String role, [String step = '01-01']) =>
        [
          for (final c in r.calls)
            if (c.role == role && c.env['AGENT_STEP'] == step) c,
        ];

    Future<(FakeRunner, FakeGates)> run() async {
      final gates = FakeGates();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      return (runner, gates);
    }

    test('a refactor step skips red and runs green, polish and check '
        '(A24)', () async {
      final (runner, gates) = await run();
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['green', 'polish', 'done']);
      expect(calls(runner, 'test-writer'), isEmpty);
      expect(calls(runner, 'implementer'), isNotEmpty);
      expect(gates.calls, isNot(contains('red topic 01-01')));
      expect(gates.calls, contains('green topic 01-01'));
    });

    test('every agent launch of a refactor step carries AGENT_TDD=refactor '
        '(A24)', () async {
      final (runner, _) = await run();
      final launches = [
        for (final c in runner.calls)
          if (c.env['AGENT_STEP'] == '01-01') c,
      ];
      expect(launches, isNotEmpty);
      expect(launches.map((c) => c.env['AGENT_TDD']).toSet(), {'refactor'});
      expect(
        runner.calls
            .where((c) => c.env['AGENT_STEP'] == '01-02')
            .map((c) => c.env['AGENT_TDD'])
            .toSet(),
        {'strict'},
      );
    });

    test('the refactor green brief allows moving and splitting tests and '
        'forbids changing assertions (A24)', () async {
      final (runner, _) = await run();
      final brief = calls(runner, 'implementer').first.prompt;
      expect(brief, contains('move'));
      expect(brief, contains('split'));
      expect(brief, contains('exact name'));
      expect(brief, contains('assertion'));
      expect(brief, isNot(contains('without touching any test')));
      expect(brief, isNot(contains('Harness pitfalls')));
    });

    test(
      'the green gate of a refactor step accepts test edits (A24)',
      () async {
        f.write('packages/demo/test/moved_test.dart', 'void main() {}\n');
        final r = await green(
          await StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws)),
        );
        expect(r.ok, isTrue, reason: r.summary);
        expect(r.data['test_edits'], isEmpty);
      },
    );

    test('(guard) a strict step still runs red first (A28)', () async {
      final (runner, gates) = await run();
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-02') c.phase,
      ];
      expect(phases.first, 'red');
      expect(calls(runner, 'test-writer', '01-02'), isNotEmpty);
      expect(gates.calls, contains('red topic 01-02'));
    });
  });
}
