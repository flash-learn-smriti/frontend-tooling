import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';

class LedgerAttempt {
  const LedgerAttempt({
    required this.launchId,
    required this.key,
    required this.rung,
    required this.attempt,
  });

  final String launchId;
  final String key;
  final int rung;
  final int attempt;
}

LedgerRow agentLedgerRow(AgentSpec spec, AgentOutcome o, LedgerAttempt at) =>
    LedgerRow.agent(
      launch: at.launchId,
      key: at.key,
      role: spec.role,
      rung: at.rung,
      attempt: at.attempt,
      model: spec.model,
      effort: spec.effort,
      session: o.sessionId,
      subtype: o.subtype,
      status: o.status,
      turns: o.turns,
      durationMs: o.durationMs,
      usage: o.usage,
      costUsd: o.costUsd,
      calls: o.calls,
      firstContext: o.firstContext,
      peakContext: o.peakContext,
      tools: o.tools,
      denials: o.denials.take(10).toList(),
    );
