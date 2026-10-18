---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# Phase

One step phase as a strategy. Interface in `tool/agentctl/lib/src/chain/domain/phase.dart`;
implementations `RedPhase`, `GreenPhase`, `SnapPhase`, `PolishPhase`, `CheckPhase` in
`chain/presentation/phases/`.

## Facts

- `abstract interface class Phase { int get order; bool appliesTo(Step s); bool isDone(Step
  s); Future<void> run(Step s, {bool gateFirst = false}); }`
- From today's `runStep`: red 10 (applies `hasRed(s)`, done `has('red', step: s.id)`), green
  20 (`s.tdd != 'characterize'`, `has('green', …)`), snap 30 (`s.goldens.isNotEmpty`,
  `has('snap', …)`, ignores `gateFirst`), polish 40 (always, `has('polish', …)`), check 50
  (always, never done, ignores `gateFirst`).
- [[specs/break_chain_runner/notes/step_pipeline|StepPipeline]] runs them sorted by `order`: skip one that doesn't
  apply or is done, else `run(s, gateFirst: human)`, then `human = false`.
- Registered `@LazySingleton(as: Phase, scope: 'run')`; the container needs
  `@InjectableInit(allowMultipleRegistrations: true)` (04-02) and `pushRunScope` enables
  multiple registrations before `initRunScope()` (07-01). Adding a phase: one file, one
  annotation.

## Decisions

D3, D29
