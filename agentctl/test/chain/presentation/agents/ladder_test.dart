import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/config.dart' show Budgets, LadderConfig, RoleRungs;
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/roles.dart' show Rung;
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
    'a failed gate climbs the ladder and records the rung that passed',
    () async {
      // Each rung gets two fresh attempts before escalating.
      final gates = FakeGates()
        ..script['green'] = List.filled(4, false, growable: true);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      final green = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
      expect(green.trailers['Rung'], '3');
      final implementers = runner.calls
          .where((s) => s.env['AGENT_KEY'] == '01-01/green')
          .toList();
      expect(implementers.map((s) => '${s.model} ${s.effort}'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
        'sonnet high',
      ]);
      expect(implementers.last.prompt, contains('green failed'));
      expect(implementers.map((s) => s.maxTurns).toSet(), {30});
    },
  );

  test('a failed gate is retried by a fresh session with the failure and the '
      'work so far', () async {
    final gates = FakeGates()..script['green'] = [false];
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
    ).run();
    final green = runner.calls
        .where((s) => s.env['AGENT_KEY'] == '01-01/green')
        .toList();
    expect(green, hasLength(2));
    expect(green[1].resume, isFalse);
    expect(green[1].sessionId, isNot(green[0].sessionId));
    expect(green[1].model, green[0].model);
    expect(green[1].effort, green[0].effort);
    expect(green[1].prompt, contains('green failed'));
    expect(green[1].prompt, contains('Work so far'));
    expect(green[1].prompt, contains('01-01/green'));
    final commit = (await chainCommits(f))
        .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
    expect(commit.trailers['Rung'], '1');
  });

  test('five failed rungs halt with a report and label the PR', () async {
    final gates = FakeGates()
      ..script['red'] = List.filled(15, false, growable: true);
    final gh = FakeGitHub();
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: gh,
    ).run();
    expect(code, 1);
    expect(gh.events, contains('labels [agent:halted]'));
    expect(gh.events.any((e) => e.startsWith('comment ## ⛔')), isTrue);
    // Rung 5 is preceded by the read-only diagnosis.
    expect(runner.calls.map((s) => s.role), contains('diagnostician'));
    expect(
      runner.calls.where((s) => s.role == 'test-writer').last.model,
      'opus',
    );
    expect(File(paths.inProgress).existsSync(), isFalse);
  });

  group('the ladder', () {
    FakeRunner agents() => FakeRunner((spec) => defaultAgent(f, spec));

    Future<int> runWith(
      FakeRunner runner,
      FakeGates gates, {
      LadderConfig ladder = const LadderConfig(),
      Budgets budgets = const Budgets(),
      List<String>? log,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
      ladder: ladder,
      budgets: budgets,
      log: log,
    ).run();

    List<String> models(FakeRunner r, String role, String key) => [
      for (final s in r.calls)
        if (s.role == role && s.env['AGENT_KEY'] == key)
          '${s.model} ${s.effort}',
    ];

    List<Map<String, Object?>> noProgress() => [
      for (final r in Ledger(paths.ledger('01')).read())
        if (r['kind'] == 'no_progress') r,
    ];

    test('the test-writer starts at rung 2 when config says so', () async {
      final runner = agents();
      final code = await runWith(
        runner,
        FakeGates(),
        ladder: const LadderConfig(roles: {'test-writer': RoleRungs(start: 2)}),
      );
      expect(code, 0);
      expect(models(runner, 'test-writer', '01-01/red'), ['sonnet medium']);
      expect(models(runner, 'implementer', '01-01/green'), ['sonnet low']);
      final red = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'red');
      expect(red.trailers['Rung'], '2');
    });

    test('an identical failure twice skips the rest of the model, '
        'and the third halts as stuck', () async {
      final gates = FakeGates()
        ..identical.add('red')
        ..script['red'] = List.filled(15, false, growable: true);
      final runner = agents();
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: gh,
      ).run();
      expect(code, 1);
      expect(models(runner, 'test-writer', '01-01/red'), [
        'sonnet low',
        'sonnet low',
        'opus medium',
      ]);
      expect(runner.calls.map((s) => s.role), isNot(contains('diagnostician')));
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], startsWith('stuck:'));
      expect(halt['reason'], contains('3 times'));
      expect(halt['exhausted'], isFalse);
      expect(halt['overridable'], isTrue);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        [for (final r in noProgress()) (r['action'], r['rung'])],
        [('skip', 1), ('halt', 4)],
      );
      expect(noProgress().map((r) => r['fingerprint']).toSet(), hasLength(1));
      expect(noProgress().first['key'], '01-01/red');
    });

    test('the attempt after a skip is told nothing changed, and may still '
        'pass', () async {
      final gates = FakeGates()
        ..identical.add('green')
        ..script['green'] = [false, false]
        ..failure['green'] = {'failing_tests': 3};
      final runner = agents();
      expect(await runWith(runner, gates), 0);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'opus medium',
      ]);
      final launches = runner.calls
          .where((s) => s.env['AGENT_KEY'] == '01-01/green')
          .toList();
      expect(launches[1].prompt, isNot(contains('changed nothing')));
      expect(launches[2].prompt, contains('changed nothing the gate can see'));
      final green = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
      expect(green.trailers['Rung'], '4');
      expect(noProgress().single['action'], 'skip');
    });

    test('a gate that always answers alike costs three launches, not '
        'eleven', () async {
      final gates = FakeGates()
        ..identical.add('red')
        ..failure['red'] = {'summary': '4 planned case(s) missing'}
        ..script['red'] = List.filled(30, false, growable: true);
      final runner = agents();
      expect(await runWith(runner, gates), 1);
      expect(runner.calls.where((s) => s.role == 'test-writer'), hasLength(3));
    });

    test('with only one model there is nowhere to skip to: stuck at the '
        'second identical failure', () async {
      final gates = FakeGates()
        ..identical.add('green')
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(
          rungs: [Rung(1, 'sonnet', 'low'), Rung(2, 'sonnet', 'high')],
        ),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
      ]);
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], startsWith('stuck:'));
      expect(noProgress().single['action'], 'halt');
    });

    test('failures that differ each time climb every rung, with the '
        'diagnosis before the last', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      expect(await runWith(runner, gates), 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
        'sonnet high',
        'sonnet high',
        'opus medium',
        'opus medium',
        'opus high',
        'opus high',
      ]);
      final roles = runner.calls.map((s) => s.role).toList();
      expect(roles.where((r) => r == 'diagnostician'), hasLength(1));
      final at = roles.indexOf('diagnostician');
      expect(
        roles.sublist(0, at).where((r) => r == 'implementer'),
        hasLength(8),
      );
      expect(
        roles.sublist(at + 1).where((r) => r == 'implementer'),
        hasLength(2),
      );
      expect(noProgress(), isEmpty);
    });

    test('a role with max_rung 2 halts after rung 2', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(roles: {'implementer': RoleRungs(max: 2)}),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
      ]);
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], contains('after the last rung (rung 2)'));
      expect(halt['exhausted'], isTrue);
    });

    test('a ladder of one rung runs no diagnosis', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(
          roles: {'implementer': RoleRungs(start: 3, max: 3)},
        ),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet high',
        'sonnet high',
      ]);
      expect(runner.calls.map((s) => s.role), isNot(contains('diagnostician')));
    });
  });

  group('a gate dispute from a non-implementer', () {
    AgentOutcome disputing(AgentSpec spec) => result(spec, {
      'status': 'test_dispute',
      'summary': 'the gate misreads the test',
      'notes': 'scanner cannot see a typed fuzzProperty',
    });

    test(
      'halts when the next rung disputes too, without climbing further',
      () async {
        final gates = FakeGates()
          ..script['check'] = List.filled(10, false, growable: true);
        final runner = FakeRunner(
          (spec) =>
              spec.role == 'fixer' ? disputing(spec) : defaultAgent(f, spec),
        );
        final log = <String>[];
        final code = await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          log: log,
        ).run();
        expect(code, 1);
        expect(runner.calls.where((s) => s.role == 'fixer'), hasLength(2));
        expect(
          runner.calls.map((s) => s.role),
          isNot(contains('diagnostician')),
        );
        expect(log.join('\n'), contains('two agents in a row dispute'));
      },
    );

    test(
      'climbs on after one dispute and the next agent may still pass',
      () async {
        final gates = FakeGates()..script['check'] = [false, false, true];
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'fixer' && !disputed) {
            disputed = true;
            return disputing(spec);
          }
          return defaultAgent(f, spec);
        });
        final code = await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(code, 0);
        final fixers = runner.calls.where((s) => s.role == 'fixer').toList();
        expect(fixers, hasLength(2));
        expect(fixers.last.prompt, contains('scanner cannot see a typed'));
      },
    );
  });
}
