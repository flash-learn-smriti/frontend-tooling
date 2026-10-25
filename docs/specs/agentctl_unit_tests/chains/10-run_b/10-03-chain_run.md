---
id: 10-03
title: "ChainRun: the flow and exit codes"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/chain_run_test.dart
    cases:
      - "run brackets the ledger with run_start and a run_end carrying the exit code (A17)"
      - "a passing run does preflight, each step through the pipeline, the chain gate, bench, the spec then quality review and wrap-up, sets status finished and returns 0 (A17)"
      - "preflight returning false returns 75 and runs no step (A17)"
      - "a Halt is reported and run returns 1 (A17)"
      - "an InfraFailure is reported as an infra halt and run returns 3 (A17)"
      - "an unexpected error is reported as a crash halt and run returns 3 (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/chain_run_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for ChainRun's flow and exit codes"
---
# 10-03 · ChainRun: flow and exit codes

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The order of a run and what each kind of failure exits with are pinned on ChainRun with every
collaborator mocked (A17).

## Do

- `test/chain/presentation/chain_run_test.dart` (the path 02-01 freed): ChainRun
  (`lib/src/chain/presentation/chain_run.dart`, constructor :37) from a `RunUnit`'s `ctx`,
  `store`, `ws`, `paths`, `ledger`, `status`; `preflighter` a `MockPreflight`, `pipeline` a
  `MockStepPipeline`, `chainGate` a `MockChainGate`, `review` a `MockReviewPipeline`, `wrap` a
  `MockWrapUp`, `haltReporter` a `MockHaltReporter`, `budgetGuard` a MockBudgetGuard,
  `dependencies` a MockDependencies, `reporter` a MockGitHubReporter, `support` a real
  `RunSupport(…, infra: InfraRetry(clock: u.clock))`.
- The order: one shared list the stubs append to; the exit-code cases make `preflight` or
  `pipeline.run` throw `Halt`, `InfraFailure` or `StateError` and verify `reportHalt` got the
  halt, `infraHalt(e)`'s or `crashHalt(e, st)`'s result.
- `run_start`/`run_end` rows come from `u.ledger`; the status from
  `StatusFile.load(u.paths.status, files: u.files)`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't use the method name of the harness's chain-run builder; this file builds ChainRun directly.

## Replaces

- `test/e2e/run/wrap_up_test.dart` "run telemetry every run is bracketed by run_start and run_end" → case 1
- `test/e2e/run/wrap_up_test.dart` "run telemetry a halt writes the run note to the state dir, which no commit holds" → case 1 (the exit; and 09-04, 09-07)
- `test/e2e/run/preflight_test.dart` "stacked chains a restack that changes agentctl asks for a restart first" → case 3 (and 11-04)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures GitHub unreachable while posting the review halts as infrastructure", "infrastructure failures the preflight PR lookup failing is reported, not thrown" → case 5 (and 09-06, 09-07)
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures an unexpected exception becomes a halt with a crash log" → case 6 (and 09-06)
- cases 2 and 4 pin the order and the halt exit every end-to-end run went through.
