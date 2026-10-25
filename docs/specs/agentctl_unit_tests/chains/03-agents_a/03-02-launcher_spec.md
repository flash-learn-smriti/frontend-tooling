---
id: 03-02
title: "AgentLauncher: spec, warm, runFixed"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/agent_launcher_test.dart
    cases:
      - "spec for a ladder role takes the rung's model and effort, budgets.maxTurns and runTokens, and points AGENT_CONTEXT_FILE and AGENT_INLINED_FILE at its session's brief and inlined files (A12)"
      - "under system_prompt replace the spec's system prompt is _base.md then the role's prompt; under append it is the role's prompt alone (A12)"
      - "warm is true for a record saved 2 minutes ago and false for one saved 20 minutes ago or with no savedAt, under the default window (A12)"
      - "warm follows budgets.resumeWithin: a record 20 minutes old is warm under a 30-minute window (A12)"
      - "runFixed over a cold in-progress record of its key and role starts a new session told the earlier one stopped when the previous run ended (A12)"
      - "runFixed over a warm record of its key and role resumes that session with the interrupted prompt, writes no brief and clears the record after (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/agent_launcher_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for AgentLauncher's spec, warm and runFixed"
---
# 03-02 · AgentLauncher: spec, warm, runFixed

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a launch is specified and when a session is resumed are pinned on AgentLauncher alone (A12).

## Do

- `test/chain/presentation/agents/agent_launcher_test.dart`: AgentLauncher
  (`lib/src/chain/presentation/agents/agent_launcher.dart`, constructor :25) from a `RunUnit`'s
  `ctx`, `store`, `ws`, `paths`, `ledger`, `status` and `clock`; `runner` a FakeRunner;
  `support` a MockRunSupport stubbing `readAgentctl` (the prompt text), `sleep` and
  `requireProtected`; `budgetGuard` a MockBudgetGuard (`spent` → 0). Add both mocks to
  `test/support/mocks.dart`.
- The store's chain must hold the step (AgentLauncher reads `chain.steps` for `AGENT_TDD`): use
  the RunUnit default plan.
- In-progress records go through `InProgress.save(paths.inProgress, …, files: u.files)` with
  `savedAt` from the fake clock; "cold" is 20 minutes before `u.clock.now()`, "warm" 2 minutes.
- Session ids come from `uuid()`: capture them from `FakeRunner.calls`, never assert literals.
- Every case passes on today's code; setups and values come from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/agents/agent_launcher_test.dart` unless named:

- "the context floor every launch has an inlined list beside its brief" → case 1 (and 04-01)
- `test/e2e/agents/budget_guard_test.dart` "per-run budgets every launch carries the run token limit" → case 1 (and 03-03)
- `test/e2e/agents/budget_guard_test.dart` "per-run budgets system_prompt: replace sends the base prompt and the role's" → case 2
- "resuming only while the cache is warm a record 2 minutes old resumes its session", "… a record 20 minutes old starts a new session at the same rung", "… a record from before savedAt existed is not resumed" → case 3 (and 04-02)
- "resuming only while the cache is warm the window is configurable" → case 4
- "resuming only while the cache is warm a fixed-model role is resumed or restarted the same way" → cases 5, 6
