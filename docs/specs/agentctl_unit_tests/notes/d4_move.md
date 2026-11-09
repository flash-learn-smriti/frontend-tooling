---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D4
---
# D4 · Move

Human chain 02 moves the 26 chain-run files of `test/chain/presentation/**` to the same path under `test/e2e/` with names unchanged, so the unit tests can take the mirrored paths. `run/deps_applier_test.dart`, `step_deps_test.dart` and `gate_argv_test.dart` stay. (user)
