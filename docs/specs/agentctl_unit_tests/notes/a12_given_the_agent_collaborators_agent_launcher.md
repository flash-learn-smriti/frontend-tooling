---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A12
---
# A12 · Given the agent collaborators (agent launcher

Given the agent collaborators (agent launcher, budget guard, lessons, ladder, ladder
attempt, arbiter), when their unit tests run, then every behaviour the end-to-end cases of
`test/e2e/agents/` pinned is asserted directly on the class (return value, thrown `Halt`, ledger
rows, launches, briefs) with no git repository, temporary directory or subprocess.
