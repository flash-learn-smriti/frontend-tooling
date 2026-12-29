import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/agent_ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:test/test.dart';

const AgentSpec spec = AgentSpec(
  role: 'implementer',
  model: 'sonnet',
  effort: 'low',
  maxTurns: 5,
  sessionId: 'sess-spec',
  prompt: 'p',
  systemPrompt: 'sp',
  settingsFile: '/settings.json',
);

AgentOutcome outcome({required List<String> denials}) => AgentOutcome(
  sessionId: 'sess-out',
  subtype: 'success',
  structured: const <String, Object?>{'status': 'done'},
  turns: 4,
  durationMs: 1200,
  costUsd: 0.25,
  calls: 6,
  firstContext: 100,
  peakContext: 900,
  tools: const <String, int>{'Read': 2},
  denials: denials,
);

void main() {
  test('copies the outcome and the spec into the agent row', () {
    final AgentRow row = agentLedgerRow(
      spec,
      outcome(denials: const <String>['d0', 'd1']),
      const LedgerAttempt(
        launchId: 'launch-7',
        key: '01-01/green',
        rung: 2,
        attempt: 3,
      ),
    ) as AgentRow;

    expect(row.launch, 'launch-7');
    expect(row.key, '01-01/green');
    expect(row.role, 'implementer');
    expect(row.rung, 2);
    expect(row.attempt, 3);
    expect(row.model, 'sonnet');
    expect(row.effort, 'low');
    expect(row.session, 'sess-out');
    expect(row.subtype, 'success');
    expect(row.status, 'done');
    expect(row.turns, 4);
    expect(row.durationMs, 1200);
    expect(row.costUsd, 0.25);
    expect(row.calls, 6);
    expect(row.firstContext, 100);
    expect(row.peakContext, 900);
    expect(row.tools, <String, int>{'Read': 2});
    expect(row.denials, <String>['d0', 'd1']);
  });

  test('keeps only the first ten denials', () {
    final List<String> many = <String>[for (int i = 0; i < 12; i++) 'd$i'];
    final AgentRow row = agentLedgerRow(
      spec,
      outcome(denials: many),
      const LedgerAttempt(
        launchId: 'launch-7',
        key: '01-01/green',
        rung: 1,
        attempt: 1,
      ),
    ) as AgentRow;

    expect(row.denials, hasLength(10));
    expect(row.denials.first, 'd0');
    expect(row.denials.last, 'd9');
  });
}
