import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:mocktail/mocktail.dart';

import 'fake_runner.dart';
import 'mocks.dart';
import 'run_unit.dart';

/// An [AgentLauncher] over mocked support and budget guard, with the stubs
/// every launcher test needs.
class LauncherHarness {
  LauncherHarness._(this.launcher, this.runner, this.support, this.guard);

  /// Builds the launcher on [u]. [handler] drives the [FakeRunner],
  /// [readAgentctl] answers prompt reads and [spent] the tokens already spent
  /// under a key. [custom] replaces the fake runner in the launcher.
  factory LauncherHarness(
    RunUnit u,
    AgentOutcome Function(AgentSpec spec) handler, {
    String Function(String name) readAgentctl = _prompt,
    int Function(String key) spent = _none,
    AgentRunner? custom,
  }) {
    final fake = FakeRunner(handler);
    final support = MockRunSupport();
    final guard = MockBudgetGuard();
    when(
      () => support.readAgentctl(any()),
    ).thenAnswer((i) => readAgentctl(i.positionalArguments.single as String));
    when(() => support.sleep(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => support.requireProtected(any(), step: any(named: 'step')))
        .thenAnswer((_) async {});
    when(() => guard.checkBudget(any())).thenReturn(null);
    when(() => guard.spent(any()))
        .thenAnswer((i) => spent(i.positionalArguments.single as String));
    final launcher = AgentLauncher(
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

  final AgentLauncher launcher;
  final FakeRunner runner;
  final MockRunSupport support;
  final MockBudgetGuard guard;

  static String _prompt(String _) => 'PROMPT';
  static int _none(String _) => 0;
}

/// A successful agent run that reports `done`.
AgentOutcome doneOutcome(AgentSpec spec) => doneIn(spec.sessionId);

/// A successful agent run in session [sessionId] that reports `done`.
AgentOutcome doneIn([String sessionId = 's']) => AgentOutcome(
  sessionId: sessionId,
  subtype: 'success',
  structured: const {'status': 'done'},
);

/// The implementer spec for step `01-01` that the launcher tests run.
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
