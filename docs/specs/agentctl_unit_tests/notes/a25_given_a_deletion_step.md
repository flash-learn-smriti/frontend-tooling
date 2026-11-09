---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A25
---
# A25 · Given a deletion step

Given a deletion step, when it is reviewed, then every end-to-end case it deletes has
a row naming its replacement — a unit case (step and name), an existing test (file and name)
or a smoke case — and no deleted case lacks one.
