---
id: 04-09
title: "Run stats and PR body on rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_stats.dart
  - tool/agentctl/lib/src/orchestrator/pr_body.dart
  - tool/agentctl/lib/src/orchestrator/run_notes.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/run_notes_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run stats and PR body read LedgerRows"
---
# 04-09 · Run stats and PR body on rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]] · [[specs/agentctl_filesys/notes/gate_row|GateRow]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The pure readers of `run_stats.dart` and the PR body take typed rows; `run_notes_test`'s expected text is unchanged.

## Do

- `run_stats.dart`: `runTimes(List<LedgerRow> records, {now})` switching on `RunStartRow`/`RunEndRow`/`SleepRow` with `row.ts`; `Launch(AgentRow r)` reading its fields (`peakContext`, `Duration(milliseconds: r.durationMs)`); `launchesIn`, `gateStatsIn` (`GateRow`: `gate.split(' ').first`, `ok`, `seconds`, `packagesRun`, `packagesCached`), `rulingsIn` (`RulingRow`), `maxPassedRung` (`PassRow`) over `List<LedgerRow>`.
- `pr_body.dart`: `final records = ledger.rows()`; the chain-gate lookup over `GateRow`s whose `gate` starts with `chain-gate `; overrides over `OverrideRow`; `costReport` over `ledger.agentRows` (`AgentRow`: `usage.total`, `costUsd`, `key`, `role`, `rung`, `calls`, `peakContext`, `usage`) and `runTimes(ledger.rows(), now: now)`.
- `run_notes.dart` keeps its public signatures on `List<Map<String, Object?>>` this step and converts internally: `final rows = records.map(LedgerRow.fromJson).toList()` before calling `launchesIn`/`gateStatsIn`/`runTimes`/`maxPassedRung` (`ponytail:` until 04-10).
- `test/run_notes_test.dart` fixtures stay maps; only a direct call to a `run_stats` function may wrap its fixture in `LedgerRow.fromJson` (receiver change).

## Don't

- Don't change any rendered text or number: the note and the PR body are compared verbatim in tests.
