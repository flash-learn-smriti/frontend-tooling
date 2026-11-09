---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D11
---
# D11 · no static conflict check

`plan-check` does not intersect an upgrade with other members' pins; that would need every member's baseline and plan-order state. The run-time plan-defect halt names the pin. (user: no objection)
