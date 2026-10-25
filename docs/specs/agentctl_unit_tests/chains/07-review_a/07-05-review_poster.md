---
id: 07-05
title: "ReviewPoster"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_poster_test.dart
    cases:
      - "a confirmed finding that shows inline is posted once: one review with the summary body and one comment at its file and line (A15)"
      - "a comment GitHub lost is posted again in a second review, and the finding's comment shows once (A15)"
      - "a comment lost twice goes into a third review's body with its file, line and comment (A15)"
      - "a review that cannot be read back is not posted again; the failure is logged and needs-sync is written (A15)"
      - "a review with no confirmed finding is never read back (A15)"
      - "posting the review runs outside the display budget (A15)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/review/review_poster_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for ReviewPoster"
---
# 07-05 · ReviewPoster

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a review is posted and checked back is pinned on ReviewPoster over FakeGitHub (A15).

## Do

- `review_poster_test.dart`: ReviewPoster (`lib/src/chain/presentation/review/review_poster.dart`,
  constructor :15) from a `RunUnit`'s `ctx`, `store` (with `pr` set); `github` a FakeGitHub
  (`dropInlineComments`, `failures['reviewComments']`, `posted`, `displayed`); `repo` a real
  `Repo(u.ws, git: MockGitRepositoryInterface())` with the package's
  `templates/review-*.md` copied into `u.files` under `tool/agentctl/templates/` (read the real
  files; the `**{{id}} ·` comment template matters); `support` a real `RunSupport(…, infra:
  InfraRetry(clock: u.clock))`.
- Display budget: `FakeGitHub.displayed` records what ran inside `InfraRetry.display`; the review
  post is not among them.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/review/review_poster_test.dart` unless named:

- "the posted review checks itself a finding that shows inline is posted once" → case 1
- "the posted review checks itself a finding GitHub lost is posted again" → case 2
- "the posted review checks itself a finding lost twice goes into a review body" → case 3
- "the posted review checks itself a review that cannot be read back is not posted again" → case 4
- "the posted review checks itself a review with no findings is not read back" → case 5
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures only display writes run with the short budget" → case 6 (and 09-02, 10-01, 11-04)
