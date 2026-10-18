---
id: 02-06
title: "GateRunner"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/gate_runner.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/gates/gate_runner_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): GateRunner out of the chain run"
---
# 02-06 · GateRunner

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`GateRunner` holds `runGate` and its helpers `_spendOverride`, `offlineFailure` (static) with `_offline`, `_gateOnce`, `_cacheFlag`, `_launchGate`, `_evidence`; `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/gates/gate_runner.dart`: `class GateRunner with RunAccess`, `@LazySingleton(scope: 'run')`, holding `runGate` and its helpers `_spendOverride`, `offlineFailure` (static) with `_offline`, `_gateOnce`, `_cacheFlag`, `_launchGate`, `_evidence` moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `support` and `dependencies`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final gateRunner = GateRunner(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `gateRunner.`.
- Move groups 'a gate that fails on pub.dev', 'the watchdog' and 'a one-shot gate override' to `test/chain/presentation/gates/gate_runner_test.dart`.

## Don't

- Don't change when an override is spent or the `Agent-Override` reason is cleared: `pendingOverride` and `overrideReason` stay in `RunState`.
- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
