---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D6
---
# D6 · Step

`Step` and `TestSpec` move to `lib/src/plan/domain/entities/step.dart`, freezed over today's fields (`path`, `fields`, `body`, `issues`; `file`, `cases`) with their getters; `spec.dart` re-exports them. (user)
