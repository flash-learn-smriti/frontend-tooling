---
id: 04-02
title: The freeze snapshot includes integration_test
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/test_snapshots.dart
  - tool/agentctl/lib/src/gates/presentation/polish_gate.dart
tests:
  - file: tool/agentctl/test/gates/presentation/test_snapshots_test.dart
    cases:
      - "snapshotAt lists the .dart files under integration_test at a commit (A10)"
      - "snapshotNow reads the .dart files under integration_test in the worktree (A10)"
      - "an integration file that lost an expect after red is named by snapshotRegressions (A10)"
      - "generated files under integration_test stay out of both snapshots while their hand-written siblings are in"
      - "snapshotAt still lists the .dart files under test"
passes_at_red: ["snapshotAt still lists the .dart files under test"]
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/test_snapshots_test.dart test/check_gate_test.dart test/quick_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): integration_test files are frozen after red"
---
# 04-02 · Snapshots

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

check's `test_drift` and quick's snapshot see `integration_test/` files, so they are frozen from the newest red, red-fix
or human commit like `test/` files ([[specs/agentctl_integration_test/notes/a10_integration_frozen|A10]]).

## Do

- `test_snapshots.dart` `snapshotAt`: `git ls-tree -r --name-only <rev> -- '$dir/test' '$dir/integration_test'` (each
  `testDirs` entry), same `.dart` and generated filters.
- `polish_gate.dart` `testSnapshot`: read both directories the same way (a missing one is empty).
- Tests on the real-git `Fixture.create` of `test/_fixture.dart` (it seeds `packages/demo`), as `red_gate_test.dart` uses it: commit `packages/demo/integration_test/harness/actions.dart` (one `expect`),
  `packages/demo/integration_test/a_test.dart` and `packages/demo/test/b_test.dart`, then remove the `expect` from
  `actions.dart` in the worktree. Snapshots hold test names and assertion counts only, so a body edit with no assertion
  change is (rightly) invisible here; green's test-change check (04-01) and the edit hook (04-05) guard those.
- A generated file is one `isGenerated` accepts.

## Don't

- Don't change `testFrozenAt` or which commits refreeze tests.
