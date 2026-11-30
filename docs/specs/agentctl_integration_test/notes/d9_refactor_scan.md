---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D9
---
# D9 · integration_test is test code everywhere tests are guarded

Everything that guards test code treats `<pkg>/integration_test/` like `<pkg>/test/` ([[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]]): the freeze snapshot, `forbid_tests`, the edit hook, red's `lib/` scan and the refactor verdict's case-name and assertion scan. The refactor verdict still runs only `test/` files. `test/harness/` already counts as test code and needs no change. (user: no objection)
