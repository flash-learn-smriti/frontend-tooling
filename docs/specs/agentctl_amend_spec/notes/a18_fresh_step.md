---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A18
---
# A18 · an amendment reaches every later phase and step

Given a phase that replaces 01-01 in the run state's `chain` by an amended 01-01 (another title), when the pipeline runs the next phase of 01-01, then that phase's `appliesTo`, `isDone` and `run` all receive the amended step. A step id missing from `chain` keeps the step the pipeline was given. A later step amended during 01-01 reaches the pipeline amended, since it is read from `chain` too.

## Decisions

D13.
