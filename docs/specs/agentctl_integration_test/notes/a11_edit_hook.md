---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A11
---
# A11 · The edit hook treats integration_test as test code

Given `pre_edit.sh` and the path `apps/smriti/integration_test/harness/harness.dart`:

- the `test-writer` in `red` is allowed to write it;
- the `implementer` (`AGENT_TDD=strict`) is denied, as for a test file;
- the `test-writer` in `red-fix` is allowed, as for a `test/` helper today;
- the `implementer` with `AGENT_TDD=refactor` is allowed.

## Decisions

[[specs/agentctl_integration_test/notes/d9_refactor_scan|D9]]
