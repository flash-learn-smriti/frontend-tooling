---
id: 03-03
title: "AgentLauncher: runAgent budgets and limits"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/agent_launcher_run_agent_test.dart
    cases:
      - "runAgent checks the budget first and launches nothing when that throws; otherwise it records a launch row before the run and an agent row with the same launch id, calls, context and tools after (A12)"
      - "a runner that throws leaves the launch's in-progress record: key, role, rung, attempt, session and savedAt (A12)"
      - "runAgent caps the token limit at what is left of the phase budget, and with nothing left throws tooBig without running (A12)"
      - "a tool_leak outcome throws a Halt naming MCP after one launch (A12)"
      - "a 529 outcome after API calls sleeps 30 seconds and relaunches resumed with the token limit capped at what is left (A12)"
      - "a usage-limit error sleeps until the reset plus 90 seconds and relaunches a new session naming the limit; a success that quotes 'usage limit' does not sleep (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/agent_launcher_run_agent_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for AgentLauncher.runAgent's budgets and limits"
---
# 03-03 · AgentLauncher: runAgent

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What one launch records, spends and survives is pinned on `AgentLauncher.runAgent` (A12).

## Do

- New file beside 03-02's, same construction (`RunUnit`, FakeRunner or a `MockAgentRunner`
  where a throw is needed, MockRunSupport, MockBudgetGuard).
- `spent` is stubbed with a `thenAnswer` summing the real ledger's agent rows of the key, so the
  phase cap is real: with `phaseTokens` 1000 and 800 spent the next launch's limit is 200.
- The sleeps go through the mocked `support.sleep`: verify its durations (30 s for the 529,
  `rateLimitedUntil − now + 90 s` for the usage limit) and the `sleep` ledger row.
- `tooBig` returns a `Halt` you build; `checkBudget` throwing is stubbed with `thenThrow`.
- Every case passes on today's code; setups and values come from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't add these cases to 03-02's file (D21).

## Replaces

From `test/e2e/agents/budget_guard_test.dart` unless named:

- "state files that survive a crash every launch is in the ledger before the agent runs", "per-run budgets the ledger records each run's context and tool calls", "the token budget lets the agent that crosses it finish its phase and halts before the next launch", "state files that survive a crash a killed agent is counted by the next run" → case 1
- `test/e2e/agents/agent_launcher_test.dart` "a crash mid-agent resumes the same session on the next run", "… resuming only while the cache is warm the record carries when it was saved" → case 2 (and 04-02)
- "per-run budgets a phase stops launching once its token cap is spent", "per-run budgets every launch carries the run token limit", "state files that survive a crash the interrupted tokens count against the phase budget" → case 3
- "per-run budgets a session that loaded MCP tools halts the run" → case 4
- "per-run budgets a retry after a transient error gets only what is left of the phase budget" → case 5
- `test/e2e/agents/agent_launcher_test.dart` "a usage limit sleeps until the reset, then starts a fresh session", "a successful agent that mentions a usage limit does not sleep" → case 6
