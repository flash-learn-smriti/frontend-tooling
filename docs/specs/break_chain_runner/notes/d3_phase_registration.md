---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D3
---
# D3 · Phase registration

Each phase is `@LazySingleton(as: Phase, scope: 'run')`; the container gets `@InjectableInit(allowMultipleRegistrations: true)` (a `ponytail:`: the generator's duplicate check is off for the whole container), and `pushRunScope` calls `enableRegisteringMultipleInstancesOfOneType()` before the generated `initRunScope()` (which doesn't); `StepPipeline` takes `getAll<Phase>()` and sorts by `Phase.order` (10 … 50), never by generated order. (user: getAll; planner: order, `StepPipeline` registered by hand in `pushChainRunScope`)
