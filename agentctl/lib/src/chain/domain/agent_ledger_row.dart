import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';

LedgerRow agentLedgerRow(
  AgentSpec spec,
  AgentOutcome o, {
  required String launchId,
  required String key,
  required int rung,
  required int attempt,
}) => LedgerRow.agent(
  launch: launchId,
  key: key,
  role: spec.role,
  rung: rung,
  attempt: attempt,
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
