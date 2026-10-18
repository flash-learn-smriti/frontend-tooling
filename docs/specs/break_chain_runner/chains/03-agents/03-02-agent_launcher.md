---
id: 03-02
title: "AgentLauncher"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/agent_launcher.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/agent_launcher_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): AgentLauncher out of the chain run"
---
# 03-02 · AgentLauncher

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`AgentLauncher` holds `runAgent`, `spec`, `runFixed`, `warm`, `freshSession` and `saveInProgress` (today `_spec`, `_warm`, `_freshSession`, `_saveInProgress`) with `_timeoutRetries`; `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/agents/agent_launcher.dart`: `class AgentLauncher with RunAccess`, `@LazySingleton(scope: 'run')`, holding `runAgent`, `spec`, `runFixed`, `warm`, `freshSession` and `saveInProgress` (today `_spec`, `_warm`, `_freshSession`, `_saveInProgress`) with `_timeoutRetries` moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `support` and `budgetGuard`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final agents = AgentLauncher(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `agents.`.
- Move 'a crash mid-agent resumes the same session on the next run', 'a usage limit sleeps until the reset, then starts a fresh session' and groups 'the context floor', 'resuming only while the cache is warm' to `test/chain/presentation/agents/agent_launcher_test.dart`.

## Don't

- Don't change a launch spec's field, env key, session decision or `current.json` write.
- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
