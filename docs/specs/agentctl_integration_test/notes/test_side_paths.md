---
tags:
  - spec-note
topic: agentctl_integration_test
kind: rule
---
# Test-side paths

Test code of a package `<dir>` is everything under `<dir>/test/` or `<dir>/integration_test/`. An **integration file** is a `*_test.dart` under `<dir>/integration_test/`; its helpers (`integration_test/harness/*.dart`) and `test/harness/*.dart` are test code but not test files.

- `const testDirs = ['test', 'integration_test']`, `bool isIntegrationTest(String path)` (a `*_test.dart` whose path starts with `integration_test/` or holds `/integration_test/`) and `bool isDeviceCommand(String command)` live in `tool/agentctl/lib/src/workspace/domain/test_paths.dart`.
- `Change.isTest` (`git_entities.dart`) is true for a path with a `/test/` or `/integration_test/` segment.
- `snapshotAt` (`test_snapshots.dart`) lists every `testDirs` entry with `git ls-tree`; `testSnapshot` (`polish_gate.dart`) reads both directories.
- check's `forbid_tests` scan adds lines under `<dir>/integration_test/` to `<dir>/test/`.
- The refactor verdict's `_sourcesAt`/`_sourcesNow` read both directories for names and assertions; `testsToRun` keeps only `test/` files.
- `pre_edit.sh`: `*/integration_test/*` is a test path (`is_test=1`) and the test-writer in `red` may write it.

## Decisions

[[specs/agentctl_integration_test/notes/d9_refactor_scan|D9]], [[specs/agentctl_integration_test/notes/d6_linux_packages|D6]]
