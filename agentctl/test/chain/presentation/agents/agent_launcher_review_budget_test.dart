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

const String _kKey = 'review/spec/03-05';
const String _kStepKey = '01-01/green';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  late MockBudgetGuard guard;
  late AgentLauncher l;
  final List<AgentOutcome> outcomes = <AgentOutcome>[];

  setUpAll(() {
    registerFallbackValue(Duration.zero);
  });

  void launcher(Budgets budgets) {
    u = RunUnit(budgets: budgets);
    outcomes.clear();
    final LauncherHarness h = LauncherHarness(
      u,
      (AgentSpec spec) =>
          outcomes.isEmpty ? doneIn(spec.sessionId) : outcomes.removeAt(0),
      spent: (String key) => u.ledger.agentRows
          .where((AgentRow r) => r.key == key)
          .fold(0, (int sum, AgentRow r) => sum + r.usage.total),
    );
    runner = h.runner;
    guard = h.guard;
    l = h.launcher;
  }

  void spend(String key, int tokens) => u.ledger.record(
    LedgerRow.agent(
      launch: 'earlier-$key',
      key: key,
      role: 'x',
      rung: 1,
      attempt: 1,
      model: 'm',
      effort: 'e',
      session: 'old',
      subtype: 'success',
      usage: Usage(input: tokens),
    ),
  );

  Future<AgentOutcome> review(String role, {bool overrunOk = false}) =>
      l.runFixed(
        key: _kKey,
        role: roles[role]!,
        brief: 'BRIEF',
        overrunOk: overrunOk,
      );

  const AgentOutcome killed = AgentOutcome(
    sessionId: 's',
    subtype: 'budget_exceeded',
    usage: Usage(input: 400),
  );

  test('a review role past phase_tokens still launches while review_tokens '
      'has room (F3)', () async {
    for (final String role in <String>[
      'spec-reviewer',
      'quality-reviewer',
      'skeptic',
    ]) {
      launcher(
        const Budgets(runTokens: 5000, phaseTokens: 1000, reviewTokens: 100000),
      );
      spend(_kKey, 1500);
      final AgentOutcome o = await review(role);
      expect(o.status, 'done', reason: role);
      expect(runner.calls.single.tokenLimit, 5000, reason: role);
    }
  });

  test('a review role is capped at the review_tokens left, not the phase '
      'budget (F3)', () async {
    launcher(
      const Budgets(runTokens: 5000, phaseTokens: 100000, reviewTokens: 1000),
    );
    spend(_kKey, 800);
    await review('spec-reviewer');
    expect(runner.calls.single.tokenLimit, 200);
  });

  test('a review role with no review_tokens left throws tooBig naming the '
      'review budget (F3)', () async {
    launcher(
      const Budgets(runTokens: 5000, phaseTokens: 100000, reviewTokens: 1000),
    );
    final Halt tooBig = Halt(_kKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(_kKey, 1000);
    await expectLater(review('quality-reviewer'), throwsA(same(tooBig)));
    expect(runner.calls, isEmpty);
    verify(
      () => guard.tooBig(
        _kKey,
        any(),
        any(that: contains('1000-token review budget')),
      ),
    ).called(1);
  });

  test('a step role is still capped by phase_tokens, not review_tokens '
      '(F3)', () async {
    launcher(
      const Budgets(runTokens: 5000, phaseTokens: 1000, reviewTokens: 100000),
    );
    final Halt tooBig = Halt(_kStepKey, 'step too big: spent');
    when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
    spend(_kStepKey, 1000);
    await expectLater(
      l.runAgent(implementerSpec(l, u), key: _kStepKey, rung: 1, attempt: 1),
      throwsA(same(tooBig)),
    );
    verify(
      () => guard.tooBig(
        _kStepKey,
        '01-01',
        any(that: contains('1000-token phase budget')),
      ),
    ).called(1);
  });

  test('a reviewer killed at the run limit is retried once at the next '
      'rung and its result returned (F3)', () async {
    launcher(
      const Budgets(runTokens: 5000, phaseTokens: 100000, reviewTokens: 100000),
    );
    outcomes.add(killed);
    final AgentOutcome o = await review('spec-reviewer');
    expect(o.status, 'done');
    expect(runner.calls, hasLength(2));
    expect(u.ledger.agentRows.map((AgentRow r) => r.rung).toList(), <int>[
      0,
      1,
    ]);
    expect(u.ledger.agentRows.map((AgentRow r) => r.subtype).toList(), <String>[
      'budget_exceeded',
      'success',
    ]);
  });

  test('a reviewer killed twice halts as too big after exactly two launches, '
      'even with overrunOk (F3)', () async {
    for (final bool overrunOk in <bool>[false, true]) {
      launcher(
        const Budgets(
          runTokens: 5000,
          phaseTokens: 100000,
          reviewTokens: 100000,
        ),
      );
      final Halt tooBig = Halt(_kKey, 'step too big: reviewer');
      when(() => guard.tooBig(any(), any(), any())).thenReturn(tooBig);
      outcomes.addAll(<AgentOutcome>[killed, killed]);
      await expectLater(
        review('quality-reviewer', overrunOk: overrunOk),
        throwsA(same(tooBig)),
        reason: 'overrunOk $overrunOk',
      );
      expect(runner.calls, hasLength(2), reason: 'overrunOk $overrunOk');
    }
  });

  test('a non-review fixed role killed at the run limit is not retried '
      '(F3)', () async {
    launcher(
      const Budgets(runTokens: 5000, phaseTokens: 100000, reviewTokens: 1),
    );
    outcomes.add(killed);
    final AgentOutcome o = await l.runFixed(
      key: _kStepKey,
      role: roles['diagnostician']!,
      brief: 'BRIEF',
      overrunOk: true,
    );
    expect(o.subtype, 'budget_exceeded');
    expect(runner.calls, hasLength(1));
  });
}
