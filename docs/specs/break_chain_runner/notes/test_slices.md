---
tags:
  - spec-note
topic: break_chain_runner
kind: rule
---
# Test slices

Which tests move where. A quoted name in single quotes is a top-level `test(...)` of
`tool/agentctl/test/run_chain_test.dart`; "group" marks a top-level `group(...)` (moved
whole, with its local helpers). Destinations are under `tool/agentctl/test/chain/`.

## Facts

- 01-01: the harness (lines 48–324: `FakeGates`, `CheckGates`, `result`, `findingIds`,
  `verdicts`, `finding`, `_agentctl`, `chainFixture`, `chainParts`, `chainRun`,
  `defaultAgent`, `stackedFixture`, `chainCommits`) → `test/support/chain_run_harness.dart`
  ([[specs/break_chain_runner/notes/chain_run_harness|harness]]). `_SpyFileStore` stays. The five files importing
  `run_chain_test.dart` (`agentctl_codegen_test`, `trusted_root_test`, `restack_test`,
  `tracking_test`, `publish_plan_test`) import the harness instead.
- From `orchestrator_units_test.dart`: 'feature issue number and chain issue titles' →
  `domain/chain_titles_test.dart` (01-01); groups 'findings' → `domain/entities/finding_test.dart`
  and 'review batches' → `domain/review_batches_test.dart` (01-03); 'the token budget is
  10 × the median, from two chains on' → `presentation/agents/budget_guard_test.dart` (03-01).
- 02-01 `presentation/run/run_support_test.dart`: groups 'protected paths', 'the status file'.
- 02-02 `presentation/run/committer_test.dart`: 'a clean run commits every phase boundary
  with trailers'; group 'the secret scan'.
- 02-04 `presentation/report/github_reporter_test.dart`: group 'the board'.
- 02-05 `presentation/run/dependencies_test.dart`: group 'the SDK manifest'; 'an agent that
  adds a git dependency halts before any gate'.
- 02-06 `presentation/gates/gate_runner_test.dart`: groups 'a gate that fails on pub.dev',
  'the watchdog', 'a one-shot gate override'.
- 03-01 `presentation/agents/budget_guard_test.dart`: groups 'per-run budgets', 'the token
  budget', 'state files that survive a crash'.
- 03-02 `presentation/agents/agent_launcher_test.dart`: 'a crash mid-agent resumes the same
  session on the next run', 'a usage limit sleeps until the reset, then starts a fresh
  session'; groups 'the context floor', 'resuming only while the cache is warm'.
- 03-04 `presentation/agents/ladder_test.dart`: 'a failed gate climbs the ladder and records
  the rung that passed', 'a failed gate is retried by a fresh session with the failure and
  the work so far', 'five failed rungs halt with a report and label the PR'; groups 'the
  ladder', 'a gate dispute from a non-implementer'.
- 03-05 `presentation/agents/lessons_test.dart`: the group 'lessons' nested in 'run
  telemetry', with `seedDispute` and `ledgerOf`, as a top-level group.
- 04-02 `presentation/phases/red_phase_test.dart`: group 'a characterize step'.
- 04-03 `presentation/phases/green_phase_test.dart`: 'a test dispute ruled test_wrong commits
  a red-fix, then green', 'a human fix after a halt re-runs that phase gate first'; group
  'test disputes'.
- 04-04 `presentation/phases/snap_phase_test.dart`: group 'a step that declares goldens' (with
  `_SpyFileStore`); `presentation/phases/polish_phase_test.dart`: group 'polish'.
- 04-05 `presentation/phases/check_phase_test.dart`: 'a red check gets the fixer and a
  check-fix commit', 'a check failure outside the step halts without an agent', and the `for`
  loop over `lost_cases` / `weakened_tests`.
- 04-06 `presentation/phases/step_pipeline_test.dart`: group 'a refactor step'.
- 05-01 `presentation/gates/chain_gate_test.dart`: 'a run has no goal gate: the chain gate is
  the only workspace gate', 'a chain gate red only in tests gets one scoped fixer per failing
  package'; group 'the chain gate and its cache'.
- 05-02 `presentation/review/skeptic_test.dart`: group 'one skeptic per reviewer run'.
- 05-03 `presentation/review/review_poster_test.dart`: group 'the posted review checks itself'.
- 05-04 `presentation/review/finding_fixer_test.dart`: 'confirmed review findings are posted
  and fixed by one fixer run', 'a correctness finding in a test file asks for no new test';
  group 'review remediation'.
- 05-05 `presentation/review/review_pipeline_test.dart`: group 'the spec review'; 'the
  quality review has the chain diff inlined', 'a human commit on a halted review finding
  resolves it'.
- 06-01 `presentation/run/halt_reporter_test.dart`: groups 'infrastructure failures', 'what a
  halt report carries'; the test 'an interrupt is recorded and leaves the in-progress record'.
- 06-02 `presentation/run/wrap_up_test.dart`: 'wrap-up commits the run notes, halts of
  earlier runs included'; group 'run telemetry' (what 03-05 left of it).
- 06-03 `presentation/run/preflight_test.dart`: 'run-chain refuses a human chain before any
  branch, PR or commit (A7)', 'preflight asks GitHub for the chain PRs once', 'uncommitted
  changes without an interrupted phase stop preflight'; groups 'stacked chains', 'halt memory'.
- 07-05: what is left of `run_chain_test.dart` (the construction case, 'self hosting end to
  end', the end-to-end cases) becomes `presentation/chain_run_test.dart`.

## Decisions

D7, D16
