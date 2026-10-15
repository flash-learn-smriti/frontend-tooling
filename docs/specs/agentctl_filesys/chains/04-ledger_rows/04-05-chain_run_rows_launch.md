---
id: 04-05
title: "ChainRun's run and launch rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/core/layout/import_rules_test.dart test/core/layout/placement_rules_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): chain run writes run and launch rows as LedgerRow"
---
# 04-05 · ChainRun's run and launch rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]] · [[specs/agentctl_filesys/notes/chain_run|ChainRun]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The run bracket, interrupt, launch, agent outcome, agent watchdog and sleep records are written as typed rows; the ledger bytes don't change.

## Do

- `run()`: `ledger.record(const LedgerRow.runStart())` and `LedgerRow.runEnd(exit: exit)`; `recordInterrupt`: `LedgerRow.interrupted(key: _key)`.
- The launch loop: `LedgerRow.launch(...)` with the same values; after the run `LedgerRow.agent(launch: launchId, key:, role:, rung:, attempt:, model:, effort:, session: o.sessionId, subtype: o.subtype, status: o.status, turns: o.turns, durationMs: o.durationMs, usage: o.usage, costUsd: o.costUsd, calls: o.calls, firstContext: o.firstContext, peakContext: o.peakContext, tools: o.tools, denials: o.denials.take(10).toList())`; on timeout `LedgerRow.watchdog(key:, role:, limit: o.watchdog ?? '', session: o.sessionId)`.
- The usage-limit sleep: `LedgerRow.sleep(key: key, seconds: wait.inSeconds)`.
- `test/run_chain_test.dart` assertions read `ledger.read()` maps and don't change.

## Don't

- Don't touch the other writers (04-06) or any reader (04-10).
- Don't change a value or its type at any site (`rung` stays the rung number, `status` stays nullable).
