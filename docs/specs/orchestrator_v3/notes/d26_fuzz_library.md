---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D26
---
# D26 · Fuzz library

`kiri_check` 1.3.x behind `packages/fuzz_support`: `fuzzProperty` with fixed `fuzzSeed = 20260930`, `fuzzRuns = 100`, `shrink: false` for async bodies; `fuzzText()` generates BMP text without lone surrogates; database properties use `runs: 50`. Depends only on `flutter_test` + `kiri_check`, so `core` can use it (A31). *(planner: seed value, DB run count, and **no** re-export from `test_support` — kiri_check's top-level names would clash)*
