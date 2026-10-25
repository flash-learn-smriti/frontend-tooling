---
id: 08-03
title: "ReviewPipeline: settling and posting"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_pipeline_test.dart
    cases:
      - "a stage that already has a review commit does nothing (A15)"
      - "a confirmed finding whose last commit is a human one is resolved by hand: no fixer, the chain gate runs and its rung is the review commit's rung trailer (A15)"
      - "a finding with a review-fix or review-defer commit of the stage is not fixed again, and a deferred unreplied one is answered (A15)"
      - "with only deferrals no chain gate runs and the review commit has no rung trailer (A15)"
      - "every unsettled confirmed finding goes to the fixer in order and refuted ones never; the review commit body counts confirmed, refuted and deferred, then GitHub is synced as running (A15)"
      - "an unposted review is posted once and saved as posted; a posted one is not posted again (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/review_pipeline_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how a review stage settles its findings"
---
# 08-03 · ReviewPipeline: settling and posting

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What `ReviewPipeline.runReview` does once findings exist — skip, settle, fix, post, commit — is
pinned with every collaborator mocked (A15).

## Do

- `review_pipeline_test.dart`: ReviewPipeline (`lib/src/chain/presentation/review/review_pipeline.dart`,
  constructor :37) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`; `records` a real
  RunRecords (seed the review state with `u.files` at `u.paths.review('01', 'spec')`, complete
  and challenged, so no reviewer and no skeptic launch); `agents`, `diffs`, `skeptic`, `poster`,
  `fixer`, `chainGate`, `committer`, `reporter`, `lessons` mocks (`MockReviewDiffs`,
  `MockSkeptic`, `MockReviewPoster`, `MockFindingFixer`, `MockChainGate`, …; add the missing ones).
- A mocked `commitPhase` does not refresh the commits: seed `store` commits up front with
  `u.commit(…, review: 'spec', finding: 'S1')` for the settled cases.
- The chain gate is `chainGate.greenOrFix('review/spec/gate', <chain-gate args>, …)` returning
  the rung; read the review commit's trailers and body from the captured `commitPhase` call.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin the reviewer launches here; 08-04 does.

## Replaces

- `test/e2e/review/review_pipeline_test.dart` "a human commit on a halted review finding resolves it" → case 2
- `test/e2e/review/finding_fixer_test.dart` "review remediation a finding that cannot be fixed by rung 2 is not attempted again by a re-run" → case 3
- `test/e2e/review/finding_fixer_test.dart` "review remediation a finding that cannot be fixed by rung 2 with nothing else to fix, runs no chain gate after the review" → case 4
- `test/e2e/review/finding_fixer_test.dart` "confirmed review findings are posted and fixed by one fixer run", "review remediation a finding that cannot be fixed by rung 2 is deferred: its work is discarded, the PR says so, the next finding is processed and the chain finishes" → cases 5, 6 (and 08-01, 08-02)
- `test/e2e/review/skeptic_test.dart` "one skeptic per reviewer run a finding still without a verdict is confirmed, not dropped" → case 5 (and 07-04)
- `test/e2e/review/review_pipeline_test.dart` "the spec review resumes at the step whose review halted" → case 1 (and 08-04)
