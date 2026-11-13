---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D9
---
# D9 · outage stays infra

The deps phase rethrows an `InfraFailure` (an exhausted retry) untouched, so the run reports the infra halt. A version-solving failure is never transient, even when its output matches a transient pattern such as `503`. (user)
