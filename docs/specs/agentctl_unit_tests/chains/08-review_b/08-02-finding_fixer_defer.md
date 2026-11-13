---
id: 08-02
title: "FindingFixer: deferring"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/finding_fixer_defer_test.dart
    cases:
      - "a deferrable Halt discards the attempt: ls-tree of packages, apps and pubspec.lock, restore of those entries from HEAD, then clean of packages and apps (A15)"
      - "a deferral commits 'chore(topic): defer review finding S1' with the title and the reason as body and phase review-defer, and records a deferred row with the reason (A15)"
      - "a deferral saves the finding deferred with the reason, ensures agent:deferred, replies 'Not fixed by the agent' with the reason and saves it replied (A15)"
      - "replyDeferred logs a GateError from the reply and leaves the finding unreplied and unsaved (A15)"
      - "replyDeferred rethrows an InfraFailure from the reply (A15)"
      - "replyDeferred without a PR sends nothing (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/finding_fixer_defer_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how an unfixable finding is deferred"
---
# 08-02 · FindingFixer: deferring

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a finding no fixer could fix is set aside, recorded and answered is pinned on FindingFixer
(A15).

## Do

- New file beside 08-01's, same construction; the climb throws `Halt(…, deferrable: true)` with
  the reason (`'the gate still fails after the last rung (rung 2)'`).
- Discarding: verify the MockGitRepositoryInterface calls in order (`ls-tree --name-only HEAD --
  packages apps pubspec.lock`, then `restore --staged --worktree --source=HEAD --` of what it
  listed, then `clean -fd -- packages apps`); stub `ls-tree` to list `packages`.
- The reply goes to FakeGitHub (`replyToFinding`); fail it with `failures['replyToFinding']` and
  a GateError, or an `InfraFailure` thrown by a wrapper (`InfraFailure` extends GateError, so
  the logged case must use a plain GateError).
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/review/finding_fixer_test.dart`:

- "review remediation a finding that cannot be fixed by rung 2 is deferred: its work is discarded, the PR says so, the next finding is processed and the chain finishes" → cases 1, 2, 3 (and 04-03, 08-03, 08-05)
- "review remediation a finding that cannot be fixed by rung 2 two agents disputing the gate in a row defer it too" → case 3 (and 04-01)
- "review remediation a finding that cannot be fixed by rung 2 a reply that cannot be sent does not fail the chain" → cases 4, 5 (and 08-05)
- case 6 pins the no-PR path the end-to-end runs never reached.
