import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/config.dart' show Budgets;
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

  test(
    'a test dispute ruled test_wrong commits a red-fix, then green',
    () async {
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
        if (spec.role == 'test-writer' &&
            spec.env['AGENT_PHASE'] == 'red-fix') {
          f.write(
            'packages/demo/test/answer_01_01_test.dart',
            'void main() {} // fixed\n',
          );
          f.write(
            'packages/demo/lib/demo.dart',
            'int answer() => 1; // implementer wip\n',
          );
          return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
        }
        return defaultAgent(f, spec);
      });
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
      final commits = await chainCommits(f);
      final phases = [for (final c in commits) '${c.step ?? '-'}/${c.phase}'];
      expect(phases.take(5), [
        '-/start',
        '01-01/red',
        '01-01/red-fix',
        '01-01/green',
        '01-01/polish',
      ]);
      final redFix = commits.firstWhere((c) => c.phase == 'red-fix');
      final files = await f.git([
        'show',
        '--name-only',
        '--format=',
        redFix.sha,
      ]);
      expect(
        files,
        'packages/demo/test/answer_01_01_test.dart',
        reason: 'red-fix commits tests only',
      );
      final disputes =
          jsonDecode(File(paths.disputes).readAsStringSync()) as Map;
      expect((disputes['01'] as Map)['01-01'], hasLength(1));
      expect(
        Ledger(paths.ledger('01')).read().where((r) => r['kind'] == 'ruling'),
        [
          {
            'ts': isA<String>(),
            'kind': 'ruling',
            'step': '01-01',
            'verdict': 'test_wrong',
          },
        ],
      );
    },
  );

  group('test disputes', () {
    const testFile = 'packages/demo/test/answer_01_01_test.dart';

    AgentOutcome dispute(AgentSpec spec, {String? file = testFile}) =>
        result(spec, {
          'status': 'test_dispute',
          'summary': '',
          'notes': '',
          'dispute': {
            'test_file': ?file,
            'case': 'answers 42',
            'claim': 'wrong',
            'spec_quote': 'q',
          },
        });

    AgentOutcome ruling(AgentSpec spec) => result(spec, {
      'verdict': 'implementer_wrong',
      'authority': 'D1',
      'reasoning': 'r',
      'instructions': 'follow the test',
    });

    test(
      'the arbiter\'s brief holds the disputed test\'s own output',
      () async {
        final gates = FakeGates()
          ..script['t'] = [false]
          ..failure['t'] = {
            'failing': ['$testFile: answers 42\nMissingStubError: fetch'],
          };
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'implementer' && !disputed) {
            disputed = true;
            return dispute(spec);
          }
          if (spec.role == 'arbiter') return ruling(spec);
          return defaultAgent(f, spec);
        });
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
        final brief = runner.calls
            .singleWhere((c) => c.role == 'arbiter')
            .prompt;
        expect(brief, contains('What the disputed test does now'));
        expect(brief, contains('MissingStubError: fetch'));
        expect(gates.calls, contains('t $testFile'));
      },
    );

    test('a dispute without a test file runs the step\'s test files', () async {
      final gates = FakeGates();
      var disputed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer' && !disputed) {
          disputed = true;
          return dispute(spec, file: null);
        }
        if (spec.role == 'arbiter') return ruling(spec);
        return defaultAgent(f, spec);
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(gates.calls, contains('t $testFile'));
    });

    test(
      'a file the step does not own is replaced by its test files',
      () async {
        final gates = FakeGates();
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'implementer' && !disputed) {
            disputed = true;
            return dispute(spec, file: 'packages/demo/test/other_test.dart');
          }
          if (spec.role == 'arbiter') return ruling(spec);
          return defaultAgent(f, spec);
        });
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(gates.calls.where((c) => c.startsWith('t ')), ['t $testFile']);
      },
    );

    test('a second dispute in a step continues, a third halts', () async {
      final runner = FakeRunner(
        (spec) => switch (spec.role) {
          'implementer' => dispute(spec),
          'arbiter' => ruling(spec),
          _ => defaultAgent(f, spec),
        },
      );
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, 1);
      expect(runner.calls.where((c) => c.role == 'arbiter'), hasLength(2));
      expect(log.join('\n'), contains('test dispute'));
      final disputes =
          jsonDecode(File(paths.disputes).readAsStringSync()) as Map;
      expect((disputes['01'] as Map)['01-01'], hasLength(2));
    });

    test('disputes_per_step: 1 halts on the second dispute', () async {
      final runner = FakeRunner(
        (spec) => switch (spec.role) {
          'implementer' => dispute(spec),
          'arbiter' => ruling(spec),
          _ => defaultAgent(f, spec),
        },
      );
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(disputesPerStep: 1),
      ).run();
      expect(code, 1);
      expect(runner.calls.where((c) => c.role == 'arbiter'), hasLength(1));
    });
  });

  test('a human fix after a halt re-runs that phase gate first', () async {
    final gates = FakeGates()
      ..script['green'] = List.filled(10, false, growable: true);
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
    );
    await f.git(['add', '-A']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
    ]);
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
    expect(
      runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/green'),
      isEmpty,
      reason: 'the gate passed after the human fix, so no implementer ran',
    );
  });
}
