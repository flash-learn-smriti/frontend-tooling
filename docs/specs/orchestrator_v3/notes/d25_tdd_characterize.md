---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D25
---
# D25 · tdd: characterize

New mode for tests that pin existing behaviour: red needs every case to pass, no stubs, no `lib/` change (the step's `pubspec.yaml` bullets are applied in red); no green; the test-writer gets no red self-check and a failing case halts with its output even when it reports done (A47–A49). The check gate learns to see `fuzzProperty` cases. See [[specs/orchestrator_v3/notes/characterize|characterize]].
