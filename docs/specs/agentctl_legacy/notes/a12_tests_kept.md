---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A12
---
# A12 · tests kept

Given a `tdd: refactor` step, when its `check` gate runs, then every test case name the package
had at the step's start still exists (a moved test file keeps its names) and the assertion total
did not fall. Over the whole feature the only renamed cases are the rule cases D6 names; every
other case keeps its name and its assertions.

## Decisions

D3, D6, D15.
