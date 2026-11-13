---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A14
---
# A14 · Given an Agent-Phase: human fix pushed

Given an `Agent-Phase: human` fix pushed to `feat-t--01` after chain 02 started, when restack runs at the next chain boundary, then `feat-t--01` is merged into `feat-t--02`; on a conflict the merge is aborted, the run halts and nothing is pushed.
