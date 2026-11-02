---
id: 02-03
title: "A run killed at the rest of the phase budget halts naming the phase budget"
packages: [tool/agentctl]
tdd: strict
decisions: [D25]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/agent_launcher.dart
stubs: |
  // lib/src/chain/presentation/agents/agent_launcher.dart — not a tdd-stub:
  // `runAgent` keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/agents/agent_launcher_run_agent_test.dart
    cases:
      - "a run killed at the rest of the phase budget throws tooBig naming the phase budget (A24)"
      - "runFixed of a run killed at the rest of the phase budget halts as step too big, not as a missing result (A24)"
      - "a run killed at the run limit is returned for the ladder to count (A24)"
passes_at_red:
  - "a run killed at the run limit is returned for the ladder to count (A24)"
exemplar: tool/agentctl/test/chain/presentation/agents/agent_launcher_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/agent_launcher_run_agent_test.dart test/chain/presentation/agents/agent_launcher_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): a halt names the budget that stopped the run"
---
# 02-03 · Phase-capped kill

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/budget_guard|BudgetGuard]].

## Goal

A run stopped because its phase had little budget left halts once, saying the phase budget is
spent. It no longer counts as one more run over the run limit (A24).

## Do

- `agent_launcher.dart`, `runAgent`: remember whether the launch's token limit was cut to the
  phase remainder (`left < (spec.tokenLimit ?? budgets.runTokens)`). When such a run ends with
  `subtype == 'budget_exceeded'`, throw `budgetGuard.tooBig(key, step, 'its runs spent the
  ${budgets.phaseTokens}-token phase budget')`, with the same `step` as the check before the
  launch. Its ledger row is recorded first, as for every run.
- A run killed at its full limit returns as today, for the ladder to count.
- Tests build the launcher with `LauncherHarness`, as the test file's phase-budget case does:
  `Budgets(runTokens: 5000, phaseTokens: 1000)` with 600 tokens spent leaves 400, and the
  harness's runner answers `budget_exceeded`.

## Don't

- Don't change the ladder's overrun count or its `agent_budget` text: after this step only
  run-limit kills reach it.
- Don't add a field to `AgentRow`.
