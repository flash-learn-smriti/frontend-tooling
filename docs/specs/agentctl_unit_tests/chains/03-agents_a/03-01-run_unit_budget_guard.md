---
id: 03-01
title: "RunUnit harness and BudgetGuard"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.2
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/budget_guard_test.dart
    cases:
      - "tokenBudget is null with one chain on record and 10 times the median, 30000, with chains of 1000, 3000 and 9000 tokens (A12)"
      - "checkBudget throws 'token budget exceeded' once the ledger's usage passes the history budget, and does nothing without history (A12)"
      - "reconcileLedger gives a launch with a transcript and no agent row one interrupted agent row that spent counts, and a second reconcile adds none (A12)"
      - "reconcileLedger leaves a launch with an agent row, or with no transcript, alone (A12)"
      - "a second launch of a session is charged only the transcript usage earlier rows did not cover (A12)"
      - "tooBig is a deferrable Halt 'step too big: <why>' at the step, not exhausted, whose details carry the gate's feedback (A12)"
exemplar: tool/agentctl/test/workspace/data/repositories/config_repository_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/budget_guard_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): RunUnit harness; unit tests for BudgetGuard"
---
# 03-01 · RunUnit and BudgetGuard

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The shared unit harness exists, and BudgetGuard's budgets and ledger reconciliation are pinned
without a git repository (A12).

## Do

- Create `test/support/run_unit.dart` with `RunUnit` exactly as the RunUnit note specifies
  (constructor, fields, default plan, `step`, `seed`, `commit`), importing `stepFile` from
  `test/_fixture.dart` and `FakeClock`, RecordingShell from `test/support/`.
- Create `test/chain/presentation/agents/budget_guard_test.dart`: BudgetGuard
  (`lib/src/chain/presentation/agents/budget_guard.dart`) built from a `RunUnit`'s `ctx`, `store`,
  `ws`, `paths` and `ledger`, all real over memory; a transcript is written at
  `paths.log(session)` with `u.files`.
- History for the budget cases is `/state/history.jsonl` (`ctx.historyPath`), one JSON line per
  chain `{"topic": "t", "chain": n, "tokens": …, "cost_usd": 0}`; read the static
  `BudgetGuard.tokenBudget('/state/history.jsonl', files: u.files)`.
- Every case passes on today's code; take setups and expected values from the end-to-end cases
  under **Replaces** (`test/e2e/agents/budget_guard_test.dart`, after 02-01).

## Don't

- Don't build a GetIt scope; construct the class directly.
- Don't change any `lib/` file; a case that fails is a finding to report, not a fix to make.

## Replaces

From `test/e2e/agents/budget_guard_test.dart`:

- "the token budget is 10 × the median, from two chains on" → case 1
- "the token budget lets the agent that crosses it finish its phase and halts before the next launch" → case 2 (and 03-03)
- "state files that survive a crash a launch with a transcript and no agent record is counted", "… reconciling twice counts a launch once", "… the interrupted tokens count against the phase budget", "… a killed agent is counted by the next run" → case 3
- "state files that survive a crash a launch with an agent record, or no transcript, is left alone" → case 4
- "state files that survive a crash a resumed session is charged only what earlier launches did not" → case 5
- "per-run budgets a run over its budget twice halts as a step too big, without reaching Opus" → case 6 (and 04-04)
