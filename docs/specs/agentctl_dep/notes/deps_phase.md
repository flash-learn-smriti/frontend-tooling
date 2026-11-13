---
tags:
  - spec-note
topic: agentctl_dep
kind: component
---
# deps phase

The step's first phase: the orchestrator applies `deps:` and `version:` and commits them before
any agent runs.

Where it lives: `DepsPhase` in `tool/agentctl/lib/src/chain/presentation/phases/deps_phase.dart`,
`@LazySingleton(as: Phase, scope: 'run')`, `order` 5.

## Facts

- `appliesTo(s)` = `s.declaresDeps`; `isDone(s)` = `has('deps', step: s.id)`.
- `run`: `infra.run('pub add', …)` around
  [[specs/agentctl_dep/notes/deps_applier|DepsApplier]]`(ws, sdk: sdk).apply(s)`, throwing the
  failure as a `GateError(message, transient:)` so outages retry like `Dependencies.pubGet`; a
  non-transient failure (or retries spent) becomes
  `Halt('${s.id} deps', "the step's deps: or version: could not be applied", details: <message>, step: s.id)`.
  Then `dependencies.resolve('${s.id} deps')` (`agentctl deps`, as today). Then
  `committer.commitPhase(subject: 'build${scopeOf(s)}: ${s.id} deps and version', trailers: trailersFor('deps', step: s.id), scope: CommitScope(allowed: (p) => p == 'pubspec.lock' || dirsOf(ws, s).any((d) => p == '$d/pubspec.yaml')))`.
  The workspace has one lock, at the root; no package has its own.
- `deps` joins `phases` in `lib/src/orchestrator/trailers.dart`.
- `nextUnit` (`run_access.dart`) names `<id>/deps` before red when `declaresDeps` and no deps
  commit exists.
- Not overridable: no gate verdict, and `gate_override.dart`'s `_allowed` already names only
  red, green, polish and check.
- Excluded from the agents' diff `check` judges, like `Agent-Phase: human` commits
  ([[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]]).

## Decisions

D11, D19, D28.
