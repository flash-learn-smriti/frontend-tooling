---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D30
---
# D30 · Stale findings

Once `Finding` is frozen, `challengeFindings` re-reads every finding by id (`current(f)`) before checking `challenged` or ruling it, so its local lists never hold stale copies (else a needless `-retry` skeptic runs and real verdicts are overwritten). *(planner, plan-critic)*
