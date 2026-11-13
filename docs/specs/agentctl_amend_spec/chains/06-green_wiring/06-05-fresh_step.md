---
id: 06-05
title: "Every phase sees the step as the run state now holds it"
packages: [tool/agentctl]
tdd: strict
decisions: [D13]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/step_pipeline.dart
stubs: |
  // lib/src/chain/presentation/phases/step_pipeline.dart — not a tdd-stub:
  // `run` keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
    cases:
      - "a phase that amends the step in the run state hands the amended step to the next phase (A18)"
      - "a step missing from the chain keeps the step it was given (A18)"
passes_at_red:
  - "a step missing from the chain keeps the step it was given (A18)"
exemplar: tool/agentctl/test/chain/presentation/phases/step_pipeline_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/step_pipeline_test.dart"
forbid: ['\bprint\(', 'Plan\.load']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): each phase reads the step from the run state"
---
# 06-05 · Fresh step

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/green_phase|GreenPhase]].

## Goal

An amendment made during green reaches snap, polish and check, and every later step (A18).

## Do

- `step_pipeline.dart`: before each phase's `appliesTo`, `isDone` and `run`, re-read the step as
  `chain.steps.firstWhere((x) => x.id == s.id, orElse: () => s)`. Pass that step to all three.
- The amending case's first phase (order 10) replaces 01-01 in `u.store`'s `chain` by
  `Step.parse(path, stepFile(id: '01-01').replaceFirst('title: Step 01-01', 'title: Amended'))`.
  The second phase (order 20) records the `title` of every step it is given, in `appliesTo`,
  `isDone` and `run`, and expects `Amended` three times.
- The missing-step case passes a step parsed with id `09-09`.

## Don't

- Don't change `chain_run.dart`: the pipeline reading the step by id is enough (D13).
- Don't reload the plan from disk here: `PlanAmender.apply` already put it in the run state.
