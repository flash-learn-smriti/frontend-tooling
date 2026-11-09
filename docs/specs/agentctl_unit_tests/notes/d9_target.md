---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D9
---
# D9 · Target

"Under 60 s" is `dart test` alone in `tool/agentctl` on the 12-core dev machine, without coverage, measured by hand in 13-05 (A26). The budget code holds is the count in `test/test_layers_test.dart` (A24). (user)
