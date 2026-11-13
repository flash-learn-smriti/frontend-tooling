---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A32
---
# A32 · a resume after a gate amendment

Given a step whose last commit is `amend`, when the run resumes, then the first phase that runs re-runs its gate before any agent: red when the step has no red commit, check when green is done. Green, seeding its ruling from `disputes.json`, skips every entry whose dispute names a `gate`.

## Decisions

D12, D19.
