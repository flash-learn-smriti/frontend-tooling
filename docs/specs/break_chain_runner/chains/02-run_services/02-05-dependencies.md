---
id: 02-05
title: "Dependencies"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/dependencies.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/dependencies_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Dependencies out of the chain run"
---
# 02-05 · Dependencies

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`Dependencies` holds `resolve`, `pubGet`, `dependencyHalt` (today `_resolve`, `_pubGet`, `_dependencyHalt`) and `resolveDependencies` / `checkSdk` (`ctx`'s hooks, defaulting to `pubGet` and `verifySdk(ws.shell, sdk)`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/run/dependencies.dart`: `class Dependencies with RunAccess`, `@LazySingleton(scope: 'run')`, holding `resolve`, `pubGet`, `dependencyHalt` (today `_resolve`, `_pubGet`, `_dependencyHalt`) and `resolveDependencies` / `checkSdk` (`ctx`'s hooks, defaulting to `pubGet` and `verifySdk(ws.shell, sdk)`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and no collaborator. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final dependencies = Dependencies(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `dependencies.`.
- `ChainRun` keeps `Future<void> resolveDependencies() => dependencies.resolveDependencies();` (a test calls it); the `late final` fields go.
- Move group 'the SDK manifest' and 'an agent that adds a git dependency halts before any gate' to `test/chain/presentation/run/dependencies_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
