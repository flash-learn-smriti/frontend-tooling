---
id: 04-06
title: "StepPipeline"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D10, D16, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/step_pipeline.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/step_pipeline_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): StepPipeline runs the phases"
---
# 04-06 · StepPipeline

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/phase|Phase]] · [[specs/break_chain_runner/notes/step_pipeline|StepPipeline]].

## Goal

A step runs through the [[specs/break_chain_runner/notes/step_pipeline|StepPipeline]] over the five phases sorted by `order`, exactly as `runStep` does today (A3, A5).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/presentation/phases/step_pipeline.dart`: `StepPipeline` per its note — `with RunAccess`, public `final List<Phase> phases` sorted by `order` at construction, `run(Step s)` the generic loop of the [[specs/break_chain_runner/notes/phase|Phase]] note. Not annotated: 07-02 registers it.
- `run_chain.dart`: delete `runStep`; `late final pipeline = StepPipeline(ctx: ctx, store: store, phases: [red, green, snap, polish, check])`; `_run` calls `pipeline.run(s)`.
- Move group 'a refactor step' to `test/chain/presentation/phases/step_pipeline_test.dart`.

## Don't

- Don't keep any per-phase `if` in the pipeline: what to skip is each phase's `appliesTo` and `isDone`.
- Don't pass `gateFirst` differently from today: true only to the first phase that runs after a human commit.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
