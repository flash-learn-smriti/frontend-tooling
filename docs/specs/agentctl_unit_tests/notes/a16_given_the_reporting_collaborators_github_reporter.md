---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A16
---
# A16 · Given the reporting collaborators (GitHub reporter

Given the reporting collaborators (GitHub reporter, halt reporter, wrap-up), when their
unit tests run, then every behaviour `test/e2e/report/` and the reporting cases of
`test/e2e/run/` pinned is asserted on the class over FakeGitHub and FakeBoard.
