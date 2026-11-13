---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A23
---
# A23 · Given tdd: refactor

Given `tdd: refactor`, when plan-check runs, then a step with no `tests:` and 1–3 `files:` passes in any package; one with `tests:`, `stubs:`, `goldens:` or `passes_at_red:` is rejected.
