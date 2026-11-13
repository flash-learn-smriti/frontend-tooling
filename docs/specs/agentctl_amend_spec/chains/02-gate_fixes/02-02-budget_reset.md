---
id: 02-02
title: "A human commit resets the phase budget of its step"
packages: [tool/agentctl]
tdd: strict
decisions: [D24]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/budget_guard.dart
stubs: |
  // lib/src/chain/presentation/agents/budget_guard.dart — not a tdd-stub:
  // `runs` and `spent` keep their signatures and count from the step's
  // newest human commit.
tests:
  - file: tool/agentctl/test/chain/presentation/agents/budget_guard_test.dart
    cases:
      - "spent counts only the key's runs after its step's newest human commit (A23)"
      - "runs leaves out the overruns before that human commit (A23)"
      - "a run without a ts counts as older than the human commit (A23)"
      - "a human commit of another step resets nothing (A23)"
      - "with no human commit every run of the key counts (A23)"
passes_at_red:
  - "a human commit of another step resets nothing (A23)"
  - "with no human commit every run of the key counts (A23)"
exemplar: tool/agentctl/test/chain/presentation/agents/budget_guard_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/budget_guard_test.dart test/chain/presentation/agents/ladder_attempt_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): a human fix resets the phase budget"
---
# 02-02 · Budget reset

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/budget_guard|BudgetGuard]] · [[specs/agentctl_amend_spec/notes/trailer_commit|TrailerCommit]].

## Goal

After a "step too big" halt, a human who fixes the step and re-runs gets a fresh phase budget,
instead of a second halt at once on the runs that came before the fix (A23).

## Do

- `budget_guard.dart`, `runs(key)`: the newest commit in `commits` whose phase is `human`, whose
  `time` is set, and whose step `st` has `key == st || key.startsWith('$st/')`, sets a cut-off.
  With one, keep only the rows of `key` whose `ts` is after its `time`; a row with no `ts` is
  older. Without one, keep every row as today.
- `spent` and the ladder's overrun count read `runs`, so both reset. Update the doc
  comments of `runs` and `spent` to say so.
- `RunUnit.commit` (`test/support/run_unit.dart`) gains an optional `DateTime? time`, passed to
  `TrailerCommit`.
- Tests on `RunUnit()` with the real guard, as the exemplar builds it. Rows are recorded with
  `u.ledger.record`, `u.clock.advance` between them, and the human commit is
  `u.commit('h1', '01-01', 'human', time: …)` between two rows of `01-01/green`.

## Don't

- Don't reset on a human commit with no `time`: the guard can't place it.
- Don't touch `reconcileLedger` or `tooBig`.
