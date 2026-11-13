---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A6
---
# A6 · an edit outside the chain's steps is refused

Given 01-02 is disputed in a chain of 01-01, 01-02 and 01-03, when the amendment edits `requirements.md`, a note, `plan.md`, 01-01, a step of chain 02 or a path of no step, then each such path gets `<path>: not a step file of chain 01 at or after 01-02`; edits of 01-02 and 01-03 get none ([[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]]).

## Decisions

D4.
