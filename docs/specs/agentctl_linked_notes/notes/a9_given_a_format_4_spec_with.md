---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A9
---
# A9 · Given a format-4 spec with specs/topic/notes/missing

Given a format-4 spec with `[[specs/topic/notes/missing]]` in `requirements.md`,
`plan.md` and a step body, when `plan-check` runs, then each file gets an issue naming the
file and the link.
