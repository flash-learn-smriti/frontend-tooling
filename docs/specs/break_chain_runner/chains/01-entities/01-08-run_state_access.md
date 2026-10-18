---
id: 01-08
title: "RunState, RunStateStore and RunAccess"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D13, D20]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/run_state.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_access.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_codegen_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): RunState and RunAccess"
---
# 01-08 · RunState, RunStateStore and RunAccess

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/run_state|RunState]] · [[specs/break_chain_runner/notes/run_state_store|RunStateStore]] · [[specs/break_chain_runner/notes/run_access|RunAccess]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`ChainRun`'s mutable state is one freezed [[specs/break_chain_runner/notes/run_state|RunState]] in a [[specs/break_chain_runner/notes/run_state_store|RunStateStore]], read and written through the [[specs/break_chain_runner/notes/run_access|RunAccess]] mixin (A1, A6).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/domain/entities/run_state.dart`: `RunState` (freezed) and `RunStateStore` per the notes; commit the generated freezed part.
- `chain/presentation/run/run_access.dart`: the `RunAccess` mixin per its note, with `has`, `lastFor`, `nextUnit`, `trailersFor`, `inRunPackages` and `where` (today `_where`) moved from `ChainRun` word for word, and the top-level `bool hasRed(Step s)` (today `ChainRun._hasRed`, which `nextUnit` calls).
- `run_chain.dart`: `class ChainRun with RunAccess`; `late final RunStateStore store = RunStateStore(RunState(baseRef: 'origin/${ctx.featBranch}', prBase: ctx.featBranch))`. Delete the mutable fields, 01-07's getters and the moved members; `ChainRun` keeps its own `resolveDependencies` / `checkSdk` fields (the mixin has no getter for `ctx`'s hooks).
- Rename the uses of today's private members to the mixin's names (`_override` → `pendingOverride`, `_overrideReason` → `overrideReason`, `_lastAgent` → `lastAgent`, `_retryUnit`, `_retryExhausted`, `_haltStale`, `_key` → `currentKey`, `_interruptRecorded`, `_started` → `started`, `_inAnyPackage` → `inRunPackages`); preflight's one-time `plan`/`chain` assignments use the setters.

## Don't

- Don't change when a state member is read or written: every assignment stays where it is, now a setter call. (Reading `plan` before preflight set it now fails a null check instead of a `LateInitializationError`; nothing does.)
- Don't add state that isn't in `ChainRun` today.
