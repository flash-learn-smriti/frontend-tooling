---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A32
---
# A32 · Given any list of 1–10 positive

Given any list of 1–10 positive durations in whole milliseconds up to 365 days, when formatted then parsed, then the list is unchanged; `[500ms]` → `"0.5s"` → `[500ms]`, `[1500ms]` → `"1.5s"`.
