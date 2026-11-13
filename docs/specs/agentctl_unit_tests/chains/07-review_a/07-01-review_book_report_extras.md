---
id: 07-01
title: "ReviewBook, overrides and golden links in the report"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.6
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_book_test.dart
    cases:
      - "addFindings numbers new findings after the existing ones with the prefix and sets each one's source (A15)"
      - "addFindings of an outcome with no findings adds none (A15)"
      - "put replaces the finding with the same id, keeps the others in order and returns the new one (A15)"
      - "markReviewed appends the unit; markComplete and markPosted set complete and posted (A15)"
  - file: tool/agentctl/test/chain/presentation/report/github_reporter_extras_test.dart
    cases:
      - "an overridden unit adds agent:overridden and a ## Overrides section naming the key and the reason to the PR body (A16)"
      - "goldenLinks lists a golden image two snap commits touched once (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/review_book_test.dart test/chain/presentation/report/github_reporter_extras_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for ReviewBook and the report's overrides and golden links"
---
# 07-01 · ReviewBook and two report details

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The review state's bookkeeping, untested today, and two GitHubReporter details the end-to-end runs
pinned are covered without a repository (A15, A16).

## Do

- `review_book_test.dart`: `ReviewBook(ReviewState(…))` (`lib/src/chain/presentation/review/review_book.dart`,
  pure); findings come from an `AgentOutcome` whose structured result has `findings`; prefix `S`
  after S1–S3 gives S4–S6.
- `github_reporter_extras_test.dart`: GitHubReporter (`lib/src/chain/presentation/report/github_reporter.dart`,
  constructor :24) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`, `ledger`, `status`, `clock`;
  `github` a FakeGitHub with the chain PR in `store.pr`; `git` a MockGitRepositoryInterface
  (`remote get-url origin` and the `diff-tree` of each snap commit); `repo` a real `Repo(u.ws,
  git: <that mock>)` with `tool/agentctl/templates/chain-pr.md` and `cost-report.md` copied into
  `u.files` from the package's `templates/` (read with `File(…).readAsStringSync()` — reading a
  real file is allowed, writing is not); `support` a real `RunSupport(…, infra:
  InfraRetry(clock: u.clock))`; `records` a real RunRecords.
- Override: record the ledger's override row on `u.ledger` (key and reason, as `gate_runner.dart`'s
  `_spendOverride` records it); `agent:overridden` and `## Overrides` come from that row
  (`pr_body.dart`), not from the store's `overrideReason`; assert
  FakeGitHub's labels and the body it was given.
- Golden links: two `snap` commits (`u.commit`) whose `diff-tree` both list
  `packages/demo/test/goldens/linux/a.png`; `goldenLinks()` holds it once.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run findings of two reviewer runs are never mixed: 2 launches for 6 findings", "… a group over skeptic_batch is split in order" → book case 1 (and 07-03)
- `test/e2e/review/review_pipeline_test.dart` "the spec review runs once per step with its diff inlined, skipping characterize steps" → book case 2 (and 08-04)
- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run records one verdict per finding in the ledger" → book case 3 (and 07-04)
- `test/e2e/review/review_pipeline_test.dart` "the spec review resumes at the step whose review halted" → book case 4 (and 08-04)
- `test/e2e/gates/gate_runner_test.dart` "a one-shot gate override skips the halted unit's gate once and records it" → report case 1 (and 06-01)
- `test/e2e/run/wrap_up_test.dart` "run telemetry a golden two snap commits touch is linked once" → report case 2
