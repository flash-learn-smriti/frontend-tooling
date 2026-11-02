---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: term
---
# agent changes

What the check gate holds to the step's packages and its `files:`: `StepContext.agentChanges` in `tool/agentctl/lib/src/step_context.dart`, read by `check` in `tool/agentctl/lib/src/gates/presentation/check_gate.dart`.

## Facts

- The step's change against its base (`changesSince(base())`, the working tree and untracked files included), kept to the paths an agent touched: a step commit that is neither `human` nor `deps`, the tracked uncommitted changes, and untracked files under `packages/`, `apps/` (and `tool/agentctl/` under self hosting).
- Protected and gate-ignored paths are left out, as before.
- `outside_files` lists a hand-written file of these that `files:` does not cover. `coveredByFiles` and `partsOf` live in `tool/agentctl/lib/src/gates/domain/files_scope.dart`.

## Decisions

D22, D23.
