---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A6
---
# A6 · the deps phase halts a plan defect

Given step 01-01 whose `pub add` prints `version solving failed`, when [[specs/agentctl_constraints/notes/deps_phase|DepsPhase]] runs it, then it throws the [[specs/agentctl_constraints/notes/plan_defect|plan defect]] halt (`where` `01-01 deps`, `overridable` false, `infra` false, `details` containing `Other pubspecs` or `No other pubspec`), after exactly one `pub add` call, with no `dependencies.resolve` and no commit.

Given a `pub add` failing with `Could not find package nope at https://pub.dev` (not transient), then the halt keeps reason `the step's deps: or version: could not be applied`.

Given every `pub add` failing with `Could not resolve host: pub.dev` until the `InfraRetry` budget is spent, then `run` throws an `InfraFailure`, not a `Halt`.

Given a step whose `deps:` has only `upgrade: ["equatable:^2.1.0"]`, then `appliesTo` is true, `pub add equatable:^2.1.0` runs, dependencies resolve and `build(demo): 01-01 deps and version` is committed.

## Decisions

D4, D9, D12.
