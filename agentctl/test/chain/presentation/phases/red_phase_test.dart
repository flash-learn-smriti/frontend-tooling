import 'dart:io';

import 'package:agentctl/src/orchestrator/claude.dart' show AgentSpec;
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

  group('a characterize step', () {
    const failingCase =
        'packages/demo/test/answer_01_01_test.dart: "answers 42"';

    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', tdd: 'characterize', stubs: ''),
      );
      await f.git(['commit', '-qam', 'characterize']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    List<AgentSpec> calls(FakeRunner r, String role, [String step = '01-01']) =>
        [
          for (final c in r.calls)
            if (c.role == role && c.env['AGENT_STEP'] == step) c,
        ];

    FakeGates failingRed() => FakeGates()
      ..script['red'] = [false, false, false]
      ..failure['red'] = {
        'summary': 'characterize: 1 planned case(s) fail: $failingCase',
        'characterize_failing': [failingCase],
      };

    test('goes from red to polish without launching an implementer '
        '(A47)', () async {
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
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'polish', 'done']);
      expect(calls(runner, 'implementer'), isEmpty);
      expect(gates.calls, isNot(contains('green topic 01-01')));
      expect(calls(runner, 'implementer', '01-02'), isNotEmpty);

      final brief = calls(runner, 'test-writer').single.prompt;
      expect(brief, contains('**finding**'));
      expect(brief, contains('pubspec.yaml'));
      expect(brief, isNot(contains('agentctl.dart red')));
      final strict = calls(runner, 'test-writer', '01-02').single.prompt;
      expect(strict, contains('pubspec.yaml'));
      expect(strict, contains('agentctl.dart red topic 01-02'));
    });

    Future<List<String>> redBriefs() async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      return [
        calls(runner, 'test-writer').single.prompt,
        calls(runner, 'test-writer', '01-02').single.prompt,
      ];
    }

    test("the test-writer's red brief asks for no pubspec change or version "
        'bump (A19)', () async {
      for (final brief in await redBriefs()) {
        expect(brief, isNot(contains('`pubspec.yaml` bullets')));
        expect(brief, isNot(contains('version bump')));
      }
    });

    test("the test-writer's red brief says the workflow applied deps: and "
        'version: and names test_dispute (A19)', () async {
      for (final brief in await redBriefs()) {
        expect(brief, contains("Dependencies and versions are the plan's"));
        expect(brief, contains('test_dispute'));
      }
    });

    test('a failing characterize case halts the chain with its output and '
        'no implementer (A48)', () async {
      final runner = FakeRunner(
        (spec) => spec.role == 'test-writer'
            ? result(spec, {
                'status': 'blocked',
                'summary': '',
                'notes': 'a case fails',
              })
            : defaultAgent(f, spec),
      );
      final log = <String>[];
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: failingRed(),
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(log.join('\n'), contains('01-01/red'));
      expect(log.join('\n'), contains('answers 42'));
      expect(calls(runner, 'test-writer'), hasLength(1), reason: 'no retry');
      expect(calls(runner, 'implementer'), isEmpty);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(File(paths.inProgress).existsSync(), isFalse);
    });

    test('a failing characterize case halts even when the test-writer reports '
        'done (A48)', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: failingRed(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(calls(runner, 'test-writer'), hasLength(1), reason: 'no ladder');
      expect(calls(runner, 'implementer'), isEmpty);
      expect(calls(runner, 'diagnostician'), isEmpty);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, isNot(contains('red')));
    });

    test('a resumed characterize step after red does not launch the '
        'implementer (A47)', () async {
      final gates = FakeGates()
        ..script['polish'] = List.filled(40, false, growable: true);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run(),
        1,
        reason: 'halts in polish, after the red commit',
      );
      await f.git(['add', '-A']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      gates.script['polish']!.clear();
      runner.calls.clear();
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
      expect(calls(runner, 'implementer'), isEmpty);
      expect(calls(runner, 'test-writer'), isEmpty);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'human', 'polish', 'done']);
    });
  });
}
