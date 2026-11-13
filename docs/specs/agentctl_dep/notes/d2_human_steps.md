---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D2
---
# D2 · Human steps

A new `agentctl step-deps <topic> <CC-SS>` (and `just step-deps`, 05-02) applies a human step's `deps:` and `version:` exactly as the deps phase does and makes the same `Agent-Phase: deps` commit; the human-chain procedure runs it first. (user)
