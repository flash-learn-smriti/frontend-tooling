---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# StepPipeline

Runs one step through its [[specs/break_chain_runner/notes/phase|phases]].
`tool/agentctl/lib/src/chain/presentation/phases/step_pipeline.dart`.

## Facts

- `StepPipeline({required RunContext ctx, required RunStateStore store, required
  List<Phase> phases})` keeps `phases` sorted by `order`; `Future<void> run(Step s)` is
  today's `runStep`: return when `has('done', step: s.id)`, log `▶ <id>  <title>`, `human =
  lastFor(s.id)?.phase == 'human'`, then the phase loop.
- Not annotated: `pushChainRunScope` (07-02) registers it as a lazy singleton built with
  `phases: getIt.getAll<Phase>()`; until then `ChainRun` passes `[red, green, snap, polish,
  check]`. `phases` is a public final field (07-04 reads it).

## Decisions

D3, D29
