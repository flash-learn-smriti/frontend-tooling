---
tags:
  - spec-note
topic: agentctl_constraints
kind: component
---
# DepsPhase

The step phase (order 5, before red) that runs [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]], resolves through `dependencies.resolve` and commits `build(<scope>): <CC-SS> deps and version` with `Agent-Phase: deps`.

Where it lives: `tool/agentctl/lib/src/chain/presentation/phases/deps_phase.dart`, `run(Step s, {bool gateFirst})`.

## Facts

- The applier runs inside `infra.run('pub add', …)`; a Left becomes `GateError(f.message, transient: f.transient)`, so only transient failures are retried, for the `InfraRetry` budget, after which `retryInfra` throws `InfraFailure` (`lib/src/core/infra_failure.dart`, a subclass of `GateError`).
- Today `on GateError` catches that `InfraFailure` too and halts as an ordinary deps halt. New: an `InfraFailure` is rethrown untouched, so `ChainRun` reports the infra halt.
- New: a `GateError` whose message is `unresolvable` halts as a [[specs/agentctl_constraints/notes/plan_defect|plan defect]]; any other keeps today's halt.

## Decisions

D4, D9.
