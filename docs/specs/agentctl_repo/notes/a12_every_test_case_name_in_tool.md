---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A12
---
# A12 · Every test case name in tool/agentctl/test

Every test case name in `tool/agentctl/test` at the feature's start exists and passes at its end, with the package's total assertion count not lower (the `tdd: refactor` gate); `structure_test.dart` passes with `claude.dart`, `repo.dart` and `github.dart` off the allowlist.
