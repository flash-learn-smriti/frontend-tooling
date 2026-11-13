---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A24
---
# A24 · Given the finished feature

Given the finished feature, when `test/test_layers_test.dart` runs, then no test file
outside `test/e2e/` calls `chainRun(` apart from `test/agentctl_codegen_test.dart` and
`test/trusted_root_test.dart`, and `test/e2e/` declares exactly five test cases.
