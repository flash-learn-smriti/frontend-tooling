---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A10
---
# A10 · Given a format-4 spec with a

Given a format-4 spec with a behaviour note no file links and a decision note linked
only from a step, when `plan-check` runs, then the behaviour note is reported as linked from
nowhere in `requirements.md` and the decision note as linked from nowhere in `plan.md`.
