---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D25
---
# D25 · a phase-capped kill names the phase budget

When `runAgent` cut a run's token limit to what the phase had left and the run is killed at it, the run halts there as `step too big: its runs spent the <n>-token phase budget`. It is not counted as an overrun, whose halt names the run limit. That was the wrong text of the duplicate halts. *(planner)*
