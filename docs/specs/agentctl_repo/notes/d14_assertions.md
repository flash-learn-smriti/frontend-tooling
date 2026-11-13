---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D14
---
# D14 · Assertions

No matcher changes, only setup and imports; where the object under test is built inside an `expect(...)` (`board_test`, `estimates_test`, `self_hosting_paths_test`) or a value call needs `.orThrow()`, the receiver may change and the matcher may not; `github_cli_test.dart` and `board_test.dart` drive the new adapters through test-only throwing wrappers. *(planner)*
