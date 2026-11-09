---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A9
---
# A9 · Given chain 01's PR is ready

Given chain 01's PR is ready and not merged, when chain 02's preflight runs, then `feat-t--02` is created from `origin/feat-t--01` and its PR targets `feat-t--01`.
