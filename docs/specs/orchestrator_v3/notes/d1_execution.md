---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D1
---
# D1 · Execution

Hybrid: chains 01–04 are [[specs/orchestrator_v3/notes/human_chain|human chains]] (`runner: human`) done by you in interactive sessions; chains 05–06 run through `agentctl`. Agents never get write access to `tool/`, `.claude/`, `docs/`, `justfile`.
