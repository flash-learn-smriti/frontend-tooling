---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D13
---
# D13 · detected by pub's text

A solve failure is recognised by `version solving failed` in pub's output (`unresolvable`), not by a new `Failure` case: the sealed union and its exhaustive switches stay as they are, and the deps phase and `step-deps` test the message. *(planner)*
