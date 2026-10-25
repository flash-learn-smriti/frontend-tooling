---
id: 04-04
title: "LadderAttempt"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/ladder_attempt_test.dart
    cases:
      - "a passing gate records a pass row with key, rung and the last failure's summary, and returns that rung (A12)"
      - "a budget_exceeded attempt below the overrun limit adds agent_budget to the failure and does not halt; an interrupted run is not an overrun (A12)"
      - "at budgets.overruns budget_exceeded runs it throws tooBig naming the runs and the run limit (A12)"
      - "a non-arbitrated test_dispute whose gate fails adds its summary and notes under agent_dispute and records the agent as the last (A12)"
      - "a haltIf halt after the gate is thrown with no further attempt (A12)"
      - "a haltIf halt is thrown even when the agent reported done (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/ladder_attempt_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for LadderAttempt"
---
# 04-04 · LadderAttempt

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

One rung's attempt — launch, gate, and what it adds to the failures — is pinned on LadderAttempt,
which has no test today (A12).

## Do

- `test/chain/presentation/agents/ladder_attempt_test.dart`: LadderAttempt
  (`lib/src/chain/presentation/agents/ladder_attempt.dart`, constructor :20) from a `RunUnit`'s
  `ctx`, `store`, `ledger`; `agents` a MockAgentLauncher (`runAgent`), `gateRunner` a
  MockGateRunner (`runGate`), `budgetGuard` a MockBudgetGuard (`runs` returns the ledger's
  agent rows you record; `tooBig` returns a `Halt` you build).
- Call `attempt(spec, key:, rung:, attempt:, gate:, step:, failures:, arbitrated:, haltIf:)` with
  a `failures` list you keep, and assert what it appended.
- With `Budgets(overruns: 2)`: one `budget_exceeded` row and one `interrupted` row do not halt;
  two `budget_exceeded` rows throw.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/agents/ladder_test.dart` "a failed gate climbs the ladder and records the rung that passed" → case 1
- `test/e2e/agents/budget_guard_test.dart` "state files that survive a crash an interrupted run is not an overrun" → case 2
- `test/e2e/agents/budget_guard_test.dart` "per-run budgets a run over its budget twice halts as a step too big, without reaching Opus" → case 3
- `test/e2e/agents/ladder_test.dart` "a gate dispute from a non-implementer climbs on after one dispute and the next agent may still pass" → case 4
- `test/e2e/phases/red_phase_test.dart` "a characterize step a failing characterize case halts the chain with its output and no implementer (A48)" → case 5 (and 05-03)
- `test/e2e/phases/red_phase_test.dart` "a characterize step a failing characterize case halts even when the test-writer reports done (A48)" → case 6
