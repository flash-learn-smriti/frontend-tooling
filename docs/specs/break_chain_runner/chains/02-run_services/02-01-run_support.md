---
id: 02-01
title: "RunSupport"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16, D31]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/run_support.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/run_support_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): RunSupport out of the chain run"
---
# 02-01 · RunSupport

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`RunSupport` holds `quiet`, `display`, `sleep`, `requireProtected`, `markGatePhase`, `readAgentctl` and `date` (today `_quiet`, `_display`, `_sleep`, `_requireProtected`, `_markGatePhase`, `_readAgentctl`, `_date`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.60.0` → `0.61.0` (first step of chain 02; no later step of the chain changes it).
- `lib/src/chain/presentation/run/run_support.dart`: `class RunSupport with RunAccess`, `@LazySingleton(scope: 'run')`, holding `quiet`, `display`, `sleep`, `requireProtected`, `markGatePhase`, `readAgentctl` and `date` (today `_quiet`, `_display`, `_sleep`, `_requireProtected`, `_markGatePhase`, `_readAgentctl`, `_date`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and no collaborator. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final support = RunSupport(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `support.`.
- Move groups 'protected paths' and 'the status file' to `test/chain/presentation/run/run_support_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
