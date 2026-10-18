---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# RunAccess

The mixin that lets moved method bodies read and write run context and state under today's
names. `tool/agentctl/lib/src/chain/presentation/run/run_access.dart`.

## Facts

- Abstract members: `RunContext get ctx`, `RunStateStore get store`.
- A getter for every [[specs/break_chain_runner/notes/run_context|RunContext]] field and for `tag`, `featBranch`,
  `branch`.
- A getter and a setter per [[specs/break_chain_runner/notes/run_state|RunState]] field (`set commits(v) =>
  store.update((s) => s.copyWith(commits: v))`); the `plan` and `chain` getters unwrap with
  `!`. Today's private names are public here: `lastAgent`, `retryUnit`, `retryExhausted`,
  `haltStale`, `currentKey`, `interruptRecorded`, `pendingOverride`, `overrideReason`,
  `started`.
- Queries over that state, moved from `ChainRun` unchanged: `has(phase, {step, review,
  finding})`, `lastFor(step)`, `nextUnit()`, `trailersFor(phase, {…})`, and
  `inRunPackages(path)` (today's `_inAnyPackage`), `where` (today's `_where`); and the
  top-level `bool hasRed(Step s)` (today's `ChainRun._hasRed`, which `nextUnit` calls).
- No getter for `ctx`'s `resolveDependencies` / `checkSdk` hooks: `ChainRun` (and later
  `Dependencies`) has a method of that name, and reads `ctx.` directly.
- `ChainRun` and every collaborator mix it in.

## Decisions

D11
