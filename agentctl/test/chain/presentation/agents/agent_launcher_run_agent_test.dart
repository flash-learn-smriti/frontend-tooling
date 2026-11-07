import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_runner.dart';
import '../../../support/launcher_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _key = '01-01/green';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  late MockRunSupport support;
  late MockBudgetGuard guard;
  late AgentLauncher l;
  final outcomes = <AgentOutcome>[];

  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue(
      const AgentSpec(
        role: 'r',
        model: 'm',
        effort: 'e',
        maxTurns: 1,
        sessionId: 's',
        prompt: 'p',
        systemPrompt: 's',
        settingsFile: 'f',
      ),
    );
  });

  AgentLauncher launcher({
    Budgets budgets = const Budgets(),
    AgentRunner? custom,
    AgentOutcome Function(AgentSpec spec)? handler,
  }) {
    u = RunUnit(budgets: budgets);
    outcomes.clear();
    final h = LauncherHarness(
      u,
      handler ??
          (spec) =>
              outcomes.isEmpty ? doneIn(spec.sessionId) : outcomes.removeAt(0),
      custom: custom,
      spent: (key) => u.ledger.agentRows
          .where((r) => r.key == key)
          .fold(0, (sum, r) => sum + r.usage.total),
    );
    runner = h.runner;
    support = h.support;
    guard = h.guard;
    return l = h.launcher;
  }

  AgentSpec specOf() => implementerSpec(l, u, _key);

  Future<AgentOutcome> run({int rung = 1, int attempt = 1}) =>
      l.runAgent(specOf(), key: _key, rung: rung, attempt: attempt);

  void spend(int tokens) => u.ledger.record(
    LedgerRow.agent(
      launch: 'earlier',
      key: _key,
      role: 'implementer',
      rung: 1,
      attempt: 1,
      model: 'm',
      effort: 'e',
      session: 'old',
      subtype: 'success',
      usage: Usage(input: tokens),
    ),
  );

  test('runAgent checks the budget first and launches nothing when that '
      'throws; otherwise it records a launch row before the run and an '
      'agent row with the same launch id, calls, context and tools after '
      '(A12)', () async {
    launcher();
    when(() => guard.checkBudget(any())).thenThrow(Halt(_key, 'over budget'));
    await expectLater(
      run(),
      throwsA(isA<Halt>().having((h) => h.reason, 'reason', 'over budget')),
    );
    expect(runner.calls, isEmpty);
    expect(u.ledger.rows(), isEmpty);

    late List<LedgerRow> beforeRun;
    launcher(
      handler: (spec) {
        beforeRun = u.ledger.rows();
        return const AgentOutcome(
          sessionId: 'ran-session',
          subtype: 'success',
          structured: {'status': 'done'},
          calls: 7,
          firstContext: 100,
          peakContext: 300,
          tools: {'Read': 2, 'Edit': 1},
        );
      },
    );
    await run();

    expect(beforeRun.single, isA<LaunchRow>());
    final rows = u.ledger.rows();
    expect(rows, hasLength(2));
    final launch = rows[0] as LaunchRow;
    final agent = rows[1] as AgentRow;
    expect(launch.key, _key);
    expect(agent.launch, launch.launch);
    expect(agent.calls, 7);
    expect(agent.firstContext, 100);
    expect(agent.peakContext, 300);
    expect(agent.tools, {'Read': 2, 'Edit': 1});
    expect(agent.session, 'ran-session');
  });

  test('a runner that throws leaves the launch\'s in-progress record: key, '
      'role, rung, attempt, session and savedAt (A12)', () async {
    final thrower = MockAgentRunner();
    launcher(custom: thrower);
    when(() => thrower.run(any())).thenThrow(StateError('killed'));
    final spec = specOf();
    await expectLater(
      l.runAgent(spec, key: _key, rung: 2, attempt: 3),
      throwsA(isA<StateError>()),
    );
    final record = InProgress.load(
      u.paths.inProgress,
      files: u.files,
      clock: u.clock,
    )!;
    expect(record.key, _key);
    expect(record.role, spec.role);
    expect(record.rung, 2);
    expect(record.attempt, 3);
    expect(record.session, 'sess-1');
    expect(record.savedAt, u.clock.now());
  });

  test('runAgent caps the token limit at what is left of the phase budget, '
      'and with nothing left throws tooBig without running (A12)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    spend(800);
    await run();
    expect(runner.calls.single.tokenLimit, 200);

    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final tooBig = Halt(_key, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(1000);
    await expectLater(run(), throwsA(same(tooBig)));
    expect(runner.calls, isEmpty);
    verify(
      () => guard.tooBig(
        _key,
        '01-01',
        any(that: contains('1000-token phase budget')),
      ),
    ).called(1);
  });

  const killed = AgentOutcome(
    sessionId: 's',
    subtype: 'budget_exceeded',
    usage: Usage(input: 400),
  );

  test('a run killed at the rest of the phase budget throws tooBig naming '
      'the phase budget (A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final tooBig = Halt(_key, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(600);
    outcomes.add(killed);
    await expectLater(run(), throwsA(same(tooBig)));
    expect(runner.calls.single.tokenLimit, 400);
    verify(
      () => guard.tooBig(
        _key,
        '01-01',
        'its runs spent the 1000-token phase budget',
      ),
    ).called(1);
    expect(
      u.ledger.agentRows.where((r) => r.subtype == 'budget_exceeded'),
      hasLength(1),
    );
  });

  test('runFixed of a run killed at the rest of the phase budget halts as '
      'step too big, not as a missing result (A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final tooBig = Halt(_key, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(600);
    outcomes.add(killed);
    await expectLater(
      l.runFixed(key: _key, role: roles['spec-reviewer']!, brief: 'BRIEF'),
      throwsA(same(tooBig)),
    );
  });

  test('a run killed at the run limit is returned for the ladder to count '
      '(A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 100000));
    outcomes.add(killed);
    final o = await run();
    expect(o.subtype, 'budget_exceeded');
    expect(runner.calls.single.tokenLimit, 5000);
    verifyNever(() => guard.tooBig(any(), any(), any()));
  });

  test('a tool_leak outcome throws a Halt naming MCP after one launch '
      '(A12)', () async {
    launcher();
    outcomes.add(const AgentOutcome(sessionId: 's', subtype: 'tool_leak'));
    await expectLater(
      run(),
      throwsA(isA<Halt>().having((h) => h.reason, 'reason', contains('MCP'))),
    );
    expect(runner.calls, hasLength(1));
  });

  test('a 529 outcome after API calls sleeps 30 seconds and relaunches '
      'resumed with the token limit capped at what is left (A12)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    outcomes.addAll([
      const AgentOutcome(
        sessionId: 's',
        isError: true,
        subtype: 'error',
        apiErrorStatus: 529,
        calls: 3,
        usage: Usage(input: 700),
      ),
      doneIn(),
    ]);
    final result = await run();
    expect(result.status, 'done');
    verify(() => support.sleep(const Duration(seconds: 30), key: _key))
        .called(1);
    expect(runner.calls, hasLength(2));
    expect(runner.calls[0].tokenLimit, 1000);
    expect(runner.calls[1].resume, isTrue);
    expect(runner.calls[1].sessionId, 'sess-1');
    expect(runner.calls[1].tokenLimit, 300);
  });

  test('a usage-limit error sleeps until the reset plus 90 seconds and '
      'relaunches a new session naming the limit; a success that quotes '
      '\'usage limit\' does not sleep (A12)', () async {
    launcher();
    outcomes.addAll([
      AgentOutcome(
        sessionId: 's',
        isError: true,
        subtype: 'error',
        text: 'You hit your usage limit',
        rateLimitedUntil: u.clock.now().add(const Duration(minutes: 10)),
      ),
      doneIn(),
    ]);
    await run();
    verify(() => support.sleep(const Duration(seconds: 690), key: _key))
        .called(1);
    final sleeps = u.ledger.rows().whereType<SleepRow>().toList();
    expect(sleeps.single.key, _key);
    expect(sleeps.single.seconds, 690);
    expect(runner.calls, hasLength(2));
    expect(runner.calls[1].sessionId, isNot('sess-1'));
    expect(runner.calls[1].resume, isFalse);
    expect(runner.calls[1].prompt, contains('by a usage limit'));

    launcher();
    outcomes.add(
      const AgentOutcome(
        sessionId: 's',
        subtype: 'success',
        text: 'I read about the usage limit in the docs',
        structured: {'status': 'done'},
      ),
    );
    await run();
    expect(runner.calls, hasLength(1));
    verifyNever(() => support.sleep(any(), key: any(named: 'key')));
    expect(u.ledger.rows().whereType<SleepRow>(), isEmpty);
  });
}
