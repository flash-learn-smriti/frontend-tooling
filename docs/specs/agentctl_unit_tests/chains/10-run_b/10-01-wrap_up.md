---
id: 10-01
title: "WrapUp"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.9
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/wrap_up_test.dart
    cases:
      - "progressFor marks earlier chains Done, this chain Ready for review dated today and later chains Pending, and sets Status and the frontmatter status to In progress (A16)"
      - "wrapUp without a wrapup commit writes the chain's run note, one note per failure and the ledger copy, then commits phase wrapup with a scope of requirements, lessons and runs only (A16)"
      - "wrapUp with a wrapup commit present commits nothing and only finishes on GitHub (A16)"
      - "finishing syncs ready for review with the narrative, marks the PR ready outside the display budget and refreshes the feature PR inside it (A16)"
      - "finishing appends the chain's topic, number, tokens and cost to the history file (A16)"
      - "narrative asks the scribe with the done commits' subjects and returns its trimmed text (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/wrap_up_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for WrapUp"
---
# 10-01 · WrapUp

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What the wrap-up writes, commits and tells GitHub is pinned on WrapUp (A16).

## Do

- `wrap_up_test.dart`: WrapUp (`lib/src/chain/presentation/run/wrap_up.dart`, constructor :36)
  from a `RunUnit`'s `ctx`, `store` (with `pr`), `ws`, `paths`, `ledger`, `status`, `clock`;
  `repo` a real `Repo(u.ws, git: <MockGitRepositoryInterface>)` with
  `tool/agentctl/templates/cost-report.md` copied into `u.files`; `github` a FakeGitHub;
  `agents` a MockAgentLauncher (`runFixed` → the narrative), `committer` a MockCommitter,
  `support` a real `RunSupport(…, infra: InfraRetry(clock: u.clock))`, `records` a
  `MockRunRecords` (`reviewTallies`), `reporter` a MockGitHubReporter, `lessons` a
  MockLessons (`appendLessons` → `''`).
- Traps: record one ledger row first (wrap-up reads the ledger file); `ctx.historyPath` is the
  RunUnit's memory path; seed `docs/specs/topic/requirements.md` with a Progress block and a
  frontmatter `status:` (copy one from this spec's requirements.md shape).
- `markReady` versus `refreshFeaturePr` and the display budget: as in 09-02, via
  `FakeGitHub.displayed`.
- Every case passes on today's code; the run note's content is already pinned by
  `test/run_notes_test.dart`.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't pin the feature PR and card moves here; 10-02 does.

## Replaces

- `test/e2e/run/wrap_up_test.dart` "wrap-up commits the run notes, halts of earlier runs included" → case 2 (and `test/run_notes_test.dart` "failuresIn lists every halt after the gates, with its reason", "each failure gets a note named after where it happened", "the chain note carries its cost in the frontmatter"; the halt-and-resume part: smoke `test/e2e/halt_and_resume_test.dart`)
- `test/e2e/run/wrap_up_test.dart` "run telemetry the wrap-up note carries the launches, the gates and the run times" → `test/run_notes_test.dart` "the chain note, from the whole ledger has one launch row per agent record, two sessions on one rung included", "the chain note, from the whole ledger tabulates every gate run, passes included", "the chain note, from the whole ledger puts run times in the frontmatter"
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures only display writes run with the short budget" → case 4 (and 07-05, 09-02, 11-04)
- cases 1, 3, 5, 6 pin what every end-to-end run's wrap-up did.
