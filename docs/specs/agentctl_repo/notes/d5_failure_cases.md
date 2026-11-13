---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D5
---
# D5 · Failure cases

`Failure.gate(text, {isTransient})` and `Failure.infra(what, lastError)` carry today's exact `GateError` and `InfraFailure` texts, so no message changes. *(planner)*
