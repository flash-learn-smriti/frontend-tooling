---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A24
---
# A24 · the halt names the budget that stopped the run

Given a phase with 400 of its 1,000 tokens left and a 5,000-token run limit, when the run is killed at 400 tokens, then it halts as `step too big: its runs spent the 1000-token phase budget`, through `runAgent` and so through `runFixed` too, and the kill is not counted as a run over the run limit. A run killed at its full run limit returns for the ladder to count as today.

## Decisions

D25.
