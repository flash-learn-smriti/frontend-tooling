---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D9
---
# D9 · one amendment per step

A step with an `amend` commit carrying its id gets no second amendment. A later step that an earlier amendment edited can still be amended on its own dispute. An amendment counts toward `disputes_per_step` like any ruling. (user: no objection)
