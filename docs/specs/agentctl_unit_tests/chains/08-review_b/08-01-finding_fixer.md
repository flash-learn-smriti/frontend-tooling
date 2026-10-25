---
id: 08-01
title: "FindingFixer: fixing"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.7
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/finding_fixer_test.dart
    cases:
      - "a correctness finding in packages/demo/lib climbs one fixer on review/spec/S1-fix with the review max rung, no last diagnosis and a quick gate requiring a new test in packages/demo, and the brief asks for a test that fails without the fix (A15)"
      - "a convention finding in lib/ and a spec finding in test/ get no --require-new-test and no new-test paragraph (A15)"
      - "remove_tests are written as JSON to the finding's allow-removed file, which the gate gets as --allow-removed and the brief names test by test (A15)"
      - "without remove_tests no allow file is written and the gate has no --allow-removed (A15)"
      - "a passing climb commits 'fix(topic): review finding S1' with the title as body and phase review-fix, review, finding and rung trailers (A15)"
      - "a non-deferrable Halt or a StateError from the climb, or a Halt from the commit, propagates with no restore, no ledger row and no reply (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/finding_fixer_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how a review finding is fixed"
---
# 08-01 · FindingFixer: fixing

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a confirmed finding is handed to one fixer, gated and committed is pinned on FindingFixer
(A15).

## Do

- `finding_fixer_test.dart`: FindingFixer (`lib/src/chain/presentation/review/finding_fixer.dart`,
  constructor :33) from a `RunUnit`'s `ctx`, `store` (with `pr`), `ws`, `paths`, `ledger`; `git`
  a MockGitRepositoryInterface (`head` → `Right('h')`, `out`), `github` a FakeGitHub,
  `ladder` a MockLadder, `committer` a MockCommitter, `reporter` a MockGitHubReporter
  (`ensureLabel`), `lessons` a MockLessons. Seed `/w/packages/demo/pubspec.yaml`.
- A finding is `Finding(id: 'S1', file:, line:, category:, title:, comment:, remove_tests:)` in a
  ReviewBook; call `fixFinding('spec', finding, book, save)`.
- Capture climb's named arguments (`key`, `role`, `phase`, `step`, `maxRung`, `diagnoseLast`,
  `gate`, `brief`) and call `brief` to read the text; the allow file is
  `u.paths.allowRemoved('01', 'S1')`, read back with `u.files`.
- A `Halt` is `Halt(where, reason, deferrable: false)` (`lib/src/orchestrator/repo.dart`).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin deferral here; 08-02 does.

## Replaces

From `test/e2e/review/finding_fixer_test.dart`:

- "review remediation a correctness finding in lib/ goes to one fixer that must add a test" → case 1
- "a correctness finding in a test file asks for no new test", "review remediation a convention finding is not asked for a new test" → case 2
- "review remediation a finding with remove_tests passes the names to the gate in a file the sandboxed gate can read" → case 3
- "review remediation a finding without remove_tests gets no --allow-removed" → case 4
- "confirmed review findings are posted and fixed by one fixer run" → case 5 (and 08-03, smoke `test/e2e/review_fix_test.dart`)
- "review remediation halts that are not deferred a protected path written by a fixer still halts", "… a secret in a fixer's change still halts", "… an infrastructure failure while a fixer works still halts" → case 6 (and 09-02; `test/workflow_git_test.dart` secret scan)
