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

const String _kKey = '01-01/green';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  late MockRunSupport support;
  late MockBudgetGuard guard;
  late AgentLauncher l;
  final List<AgentOutcome> outcomes = <AgentOutcome>[];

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
    final LauncherHarness h = LauncherHarness(
      u,
      handler ??
          (AgentSpec spec) =>
              outcomes.isEmpty ? doneIn(spec.sessionId) : outcomes.removeAt(0),
      custom: custom,
      spent: (String key) => u.ledger.agentRows
          .where((AgentRow r) => r.key == key)
          .fold(0, (int sum, AgentRow r) => sum + r.usage.total),
    );
    runner = h.runner;
    support = h.support;
    guard = h.guard;
    return l = h.launcher;
  }

  AgentSpec specOf() => implementerSpec(l, u);

  Future<AgentOutcome> run({int rung = 1, int attempt = 1}) =>
      l.runAgent(specOf(), key: _kKey, rung: rung, attempt: attempt);

  void spend(int tokens) => u.ledger.record(
    LedgerRow.agent(
      launch: 'earlier',
      key: _kKey,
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

  test('runAgent halts before launch when over budget, else records launch '
      'then agent rows (A12)', () async {
    launcher();
    when(() => guard.checkBudget(any())).thenThrow(Halt(_kKey, 'over budget'));
    await expectLater(
      run(),
      throwsA(
        isA<Halt>().having((Halt h) => h.reason, 'reason', 'over budget'),
      ),
    );
    expect(runner.calls, isEmpty);
    expect(u.ledger.rows(), isEmpty);

    late List<LedgerRow> beforeRun;
    launcher(
      handler: (AgentSpec spec) {
        beforeRun = u.ledger.rows();
        return const AgentOutcome(
          sessionId: 'ran-session',
          subtype: 'success',
          structured: <String, Object?>{'status': 'done'},
          calls: 7,
          firstContext: 100,
          peakContext: 300,
          tools: <String, int>{'Read': 2, 'Edit': 1},
        );
      },
    );
    await run();

    expect(
      beforeRun.single,
      isA<LaunchRow>().having((LaunchRow r) => r.key, 'key', _kKey),
    );
    final List<LedgerRow> rows = u.ledger.rows();
    expect(rows, hasLength(2));
    final LaunchRow launch = rows[0] as LaunchRow;
    final AgentRow agent = rows[1] as AgentRow;
    expect(launch.key, _kKey);
    expect(agent.launch, launch.launch);
    expect(agent.calls, 7);
    expect(agent.firstContext, 100);
    expect(agent.peakContext, 300);
    expect(agent.tools, <String, int>{'Read': 2, 'Edit': 1});
    expect(agent.session, 'ran-session');
  });

  test('a throwing runner leaves an in-progress record with its launch fields '
      'and savedAt (A12)', () async {
    final MockAgentRunner thrower = MockAgentRunner();
    launcher(custom: thrower);
    when(() => thrower.run(any())).thenThrow(StateError('killed'));
    final AgentSpec spec = specOf();
    await expectLater(
      l.runAgent(spec, key: _kKey, rung: 2, attempt: 3),
      throwsA(isA<StateError>()),
    );
    final InProgress record = InProgress.load(
      u.paths.inProgress,
      files: u.files,
      clock: u.clock,
    )!;
    expect(record.key, _kKey);
    expect(record.role, spec.role);
    expect(record.rung, 2);
    expect(record.attempt, 3);
    expect(record.session, 'sess-1');
    expect(record.savedAt, u.clock.now());
  });

  test('runAgent caps the token limit at the phase budget left; with none left '
      'it throws tooBig (A12)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    spend(800);
    await run();
    expect(runner.calls.single.tokenLimit, 200);

    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final Halt tooBig = Halt(_kKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(1000);
    await expectLater(run(), throwsA(same(tooBig)));
    expect(runner.calls, isEmpty);
    verify(
      () => guard.tooBig(
        _kKey,
        '01-01',
        any(that: contains('1000-token phase budget')),
      ),
    ).called(1);
  });

  const AgentOutcome killed = AgentOutcome(
    sessionId: 's',
    subtype: 'budget_exceeded',
    usage: Usage(input: 400),
  );

  test('a run killed at the rest of the phase budget throws tooBig naming '
      'the phase budget (A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final Halt tooBig = Halt(_kKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(600);
    outcomes.add(killed);
    await expectLater(run(), throwsA(same(tooBig)));
    expect(runner.calls.single.tokenLimit, 400);
    verify(
      () => guard.tooBig(
        _kKey,
        '01-01',
        'its runs spent the 1000-token phase budget',
      ),
    ).called(1);
    expect(
      u.ledger.agentRows.where((AgentRow r) => r.subtype == 'budget_exceeded'),
      hasLength(1),
    );
  });

  test('runFixed of a run killed at the phase budget halts as too big, not as '
      'missing result (A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    final Halt tooBig = Halt(_kKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(600);
    outcomes.add(killed);
    await expectLater(
      l.runFixed(key: _kKey, role: roles['implementer']!, brief: 'BRIEF'),
      throwsA(same(tooBig)),
    );
  });

  test('a review run killed at the review budget halts as too big, not as '
      'missing result (A24)', () async {
    launcher(
      budgets: const Budgets(
        runTokens: 5000,
        phaseTokens: 1000,
        reviewTokens: 1000,
      ),
    );
    final Halt tooBig = Halt(_kKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(600);
    outcomes.add(killed);
    await expectLater(
      l.runFixed(key: _kKey, role: roles['spec-reviewer']!, brief: 'BRIEF'),
      throwsA(same(tooBig)),
    );
  });

  test('a run killed at the run limit is returned for the ladder to count '
      '(A24)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 100000));
    outcomes.add(killed);
    final AgentOutcome o = await run();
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
      throwsA(
        isA<Halt>().having((Halt h) => h.reason, 'reason', contains('MCP')),
      ),
    );
    expect(runner.calls, hasLength(1));
  });

  test('a 529 after API calls sleeps 30s, then relaunches resumed with the '
      'token limit capped (A12)', () async {
    launcher(budgets: const Budgets(runTokens: 5000, phaseTokens: 1000));
    outcomes.addAll(<AgentOutcome>[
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
    final AgentOutcome result = await run();
    expect(result.status, 'done');
    verify(() => support.sleep(const Duration(seconds: 30), key: _kKey))
        .called(1);
    expect(runner.calls, hasLength(2));
    expect(runner.calls[0].tokenLimit, 1000);
    expect(runner.calls[1].resume, isTrue);
    expect(runner.calls[1].sessionId, 'sess-1');
    expect(runner.calls[1].tokenLimit, 300);
  });

  test('usage-limit error sleeps to reset plus 90s and relaunches; a quoted '
      'limit does not sleep (A12)', () async {
    launcher();
    outcomes.addAll(<AgentOutcome>[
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
    verify(() => support.sleep(const Duration(seconds: 690), key: _kKey))
        .called(1);
    final List<SleepRow> sleeps = u.ledger
        .rows()
        .whereType<SleepRow>()
        .toList();
    expect(sleeps.single.key, _kKey);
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
        structured: <String, Object?>{'status': 'done'},
      ),
    );
    await run();
    expect(runner.calls, hasLength(1));
    verifyNever(() => support.sleep(any(), key: any(named: 'key')));
    expect(u.ledger.rows().whereType<SleepRow>(), isEmpty);
  });
}
