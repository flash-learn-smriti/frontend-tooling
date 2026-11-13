---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D2
---
# D2 · runner: human

New optional step key, values `agent` (default) | `human`. plan-check rejects any other value and a chain that mixes runners (A8); `run-chain` refuses a human chain before touching git or GitHub (A7); `feature-run` stops at an unfinished human chain.
