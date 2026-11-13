---
id: 04-06
title: "ChainRun's gate, halt and review rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/core/layout/import_rules_test.dart test/core/layout/placement_rules_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): chain run writes gate, halt and review rows as LedgerRow"
---
# 04-06 · ChainRun's gate, halt and review rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/chain_run|ChainRun]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

Every remaining `ledger.append({...})` in [[specs/agentctl_filesys/notes/chain_run|ChainRun]] is a `ledger.record(LedgerRow...)`.

## Do

- Gate: `LedgerRow.gate(gate: args.join(' '), key: key, ok: g.ok, exit: g.exitCode, summary: g.summary, seconds: …, packagesRun: g.json['packages_run'] is int ? … : null, packagesCached: g.json['cached'] is List ? (g.json['cached']! as List).length : null)`; gate watchdog: `LedgerRow.gateWatchdog(key:, gate: args.join(' '), seconds:)`; override: `LedgerRow.override(key:, reason:)`.
- Ladder: `LedgerRow.pass(key:, rung:, lastFailure: failures.isEmpty ? null : failures.last.summary)`; `LedgerRow.noProgress(key:, rung: rung.number, fingerprint:, action: halting ? 'halt' : 'skip')`.
- Halt and review: `LedgerRow.halt(where: h.where, reason: h.reason, step: h.step, infra: h.infra)`; `LedgerRow.ruling(step: s.id, verdict: '${verdict['verdict']}')`; `LedgerRow.verdict(stage:, id: f.id, refuted:, source: f.source)`; `LedgerRow.deferred(stage:, id: f.id, reason: h.reason)`; `LedgerRow.lessonDropped(reason:, entry: e)`.
- `reconcileLedger`'s append becomes `LedgerRow.agent(reconciled: true, key: …, role: …, rung: …, attempt: …, model: …, effort: …, session: session, launch: '${r['launch']}', subtype: 'interrupted', usage: usage, costUsd: 0, calls: parser.calls)` reading the launch map's values with the same casts the row's `fromJson` uses (its reads stay on maps until 04-10).
- After this step `grep -n 'ledger.append' tool/agentctl/lib/src/orchestrator/run_chain.dart` is empty.

## Don't

- Don't migrate the reads (`ledger.read()`, `agentRuns`) yet (04-10).
