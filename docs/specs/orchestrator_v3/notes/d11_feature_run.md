---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D11
---
# D11 · feature-run

`just feature-run TOPIC=` runs, in order, every chain whose PR is not ready or merged, stopping at the first non-zero exit; `just feature-run` re-runs it while it exits 75 (agentctl changed), at most 10 times (A15, A16). *(planner: restart handling)*
