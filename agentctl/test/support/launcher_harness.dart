import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_runner.dart';
import 'mocks.dart';
import 'run_unit.dart';

class LauncherHarness {
  factory LauncherHarness(
    RunUnit u,
    AgentOutcome Function(AgentSpec spec) handler, {
    String Function(String name) readAgentctl = _prompt,
    int Function(String key) spent = _none,
    AgentRunner? custom,
  }) {
    final FakeRunner fake = FakeRunner(handler);
    final MockRunSupport support = MockRunSupport();
    final MockBudgetGuard guard = MockBudgetGuard();
    when(() => support.readAgentctl(any())).thenAnswer(
      (Invocation i) => readAgentctl(i.positionalArguments.single as String),
    );
    when(() => support.sleep(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => support.requireProtected(any(), step: any(named: 'step')))
        .thenAnswer((_) async {});
    when(() => guard.checkBudget(any())).thenReturn(null);
    when(() => guard.spent(any())).thenAnswer(
      (Invocation i) => spent(i.positionalArguments.single as String),
    );
    final AgentLauncher launcher = AgentLauncher(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      ledger: u.ledger,
      runner: custom ?? fake,
      status: u.status,
      clock: u.clock,
      support: support,
      budgetGuard: guard,
    );
    return LauncherHarness._(launcher, fake, support, guard);
  }
  LauncherHarness._(this.launcher, this.runner, this.support, this.guard);

  final AgentLauncher launcher;
  final FakeRunner runner;
  final MockRunSupport support;
  final MockBudgetGuard guard;

  static String _prompt(String _) => 'PROMPT';
  static int _none(String _) => 0;
}

AgentOutcome doneOutcome(AgentSpec spec) => doneIn(spec.sessionId);

AgentOutcome doneIn([String sessionId = 's']) => AgentOutcome(
  sessionId: sessionId,
  subtype: 'success',
  structured: const <String, Object?>{'status': 'done'},
);

AgentSpec implementerSpec(
  AgentLauncher l,
  RunUnit u, [
  String key = '01-01/green',
]) => l.spec(
  roles['implementer']!,
  u.ctx.ladderConfig.rungs.first,
  key,
  'green',
  '01-01',
  'sess-1',
  'demo',
  'the prompt',
);
