---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A13
---
# A13 · Given the phases and the step

Given the phases and the step pipeline (deps, red, green, snap, polish, check), when
their unit tests run, then every behaviour `test/e2e/phases/` pinned is asserted on the phase
over mocked ladder, committer and gate runner, the same way.
