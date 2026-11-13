---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D5
---
# D5 · Injection

Every collaborator is `@LazySingleton(scope: 'run')`, annotated in the step that creates it; `pushRunScope` opens the scope with the generated `initRunScope()` (07-01); `pushChainRunScope` in `chain/presentation/run/` registers `RunContext`, `RunStateStore`, the hand-built adapters and `StepPipeline` (07-02); `entry.dart` and the harness resolve `ChainRun` (07-03). (user: run scope; planner: lazy singletons, names)
