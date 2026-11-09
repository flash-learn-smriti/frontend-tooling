---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A7
---
# A7 · Given every step of chain 02

Given every step of chain 02 has `runner: human`, when `run-chain <t> 02` runs, then it exits non-zero with "chain 02 is run by hand" and creates no branch, PR or commit.
