---
tags:
  - spec-note
topic: orchestrator_v3
kind: term
---
# Characterize

`tdd: characterize` — a step that adds tests pinning behaviour the code **already has** (the property tests of requirement 2). Added in steps 01-04 (verdict) and 01-05 (run).

- **red**: the test-writer writes the listed cases; the gate needs them to compile, every case to exist and **every case to pass**; `stubs:` are forbidden (plan-check) and no file under any `lib/` may change (red gate). A failing case **halts** the run with the failing case names and output (a found bug is your call: plan a fix step).
- The test-writer applies the step's `pubspec.yaml` bullets (dev dependency, version) in red, gets no red self-check, and is told a failing case is a finding, not something to weaken.
- **Resuming after a found-bug halt**: fix the bug in `lib/` (or plan a fix step), commit it with `Agent-Phase: human` trailers on the chain branch, re-run — the red gate runs first and passes.
- **green** is skipped; **polish** and **check** run as usual.
- Diff coverage is vacuous (no `lib/` lines change).
