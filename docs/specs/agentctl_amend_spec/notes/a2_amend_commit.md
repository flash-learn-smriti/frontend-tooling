---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A2
---
# A2 · a valid amendment is committed

Given an [[specs/agentctl_amend_spec/notes/amendment|Amendment]] that changes one Do bullet and one `tests:` case of 01-02, when it is applied, then:
- the step file holds the new content;
- `PlanChecker.issues()` ran once, after the write;
- exactly one commit was made: subject `docs(topic): 01-02 amend the spec`, trailers `Phase: amend` and `Step: 01-02`, scope allowing only that file, body the summary;
- the run state's `plan` and `chain` hold the amended step;
- the result is `Right` of that commit's sha.

## Decisions

D6.
