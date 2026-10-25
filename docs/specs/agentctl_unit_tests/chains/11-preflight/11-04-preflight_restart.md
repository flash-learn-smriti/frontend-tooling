---
id: 11-04
title: "Preflight: restarts and the start commit"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_restart_test.dart
    cases:
      - "without self hosting, a different tool/agentctl tree after branch setup logs that agentctl changed and returns false before resolving or opening a PR (A17)"
      - "under self hosting, a merge-base with origin/dev other than the trusted root's ref logs that it moved and returns false (A17)"
      - "under self hosting, a merge-base equal to the trusted root's ref returns true and never compares the tree (A17)"
      - "a Halt from resolving dependencies becomes a GateError of its reason and details (A17)"
      - "with no commits since the base, preflight commits 'chore(topic): start chain 01' with start trailers and a scope that allows nothing, then pushes the branch once without force (A17)"
      - "opening the PR runs outside the display budget and the label edit inside it (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_restart_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Preflight's restarts and start commit"
---
# 11-04 · Preflight: restarts and the start commit

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

When Preflight asks for a restart, how it starts a chain and what it writes inside the display
budget are pinned (A17).

## Do

- New file using `PreflightUnit` and `happy()`; the self-hosting cases pass `selfHosting: true`
  and a `TrustedRoot` whose `ref` is `'r1'` (see `lib/src/orchestrator/trusted_root.dart`), with
  `git.out(['merge-base', 'HEAD', 'origin/dev'])` answering `'r1'` or `'r2'`.
- The tree comparison is two `ls-tree` answers for `tool/agentctl` (different for case 1).
- The start commit: `committer.refreshCommits` leaves the commits empty, and `repo.commit` /
  `committer.commitPhase` (whichever `preflight.dart` calls) is verified with its subject,
  trailers and scope (`scope.allowed('x')` is false); `repo.push` is verified once with
  `force: false` or no force argument.
- Display: `FakeGitHub.displayed` holds the label edit and not `createPr`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/preflight_test.dart` unless named:

- "stacked chains a restack that changes agentctl asks for a restart first", "stacked chains (guard) without the flag a HEAD tool/agentctl change in preflight still exits 75 (A28)" → case 1 (and 10-03)
- "stacked chains under the flag preflight exits 75 when the merge-base moved away from the root ref (A9)" → case 2
- "stacked chains under the flag a HEAD-only tool/agentctl change in preflight does not restart (A9)" → case 3
- `test/e2e/run/dependencies_test.dart` "the SDK manifest a changed SDK stops preflight before pub get runs" → case 4 (and 09-03)
- "stacked chains preflight restacks before branching and never force-pushes (A14)" → case 5 (and `test/restack_test.dart` "a human fix pushed to chain 01 is merged into chain 02 (A14)")
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures only display writes run with the short budget" → case 6 (and 07-05, 09-02, 10-01)
