---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D27
---
# D27 · Learning-steps codec

`parseSteps` / `formatSteps` move to `packages/feature_deck/lib/src/domain/codecs/learning_steps_codec.dart`; `_formatStep` writes exact decimal seconds by integer arithmetic (`500 ms` → `0.5s`, `1234 ms` → `1.234s`) (A32).
