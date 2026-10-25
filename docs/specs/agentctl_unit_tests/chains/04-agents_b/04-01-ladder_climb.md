---
id: 04-01
title: "Ladder: climbing"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.3
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/ladder_test.dart
    cases:
      - "differing failures run attempts on rungs 1, 1, 2, 2, 3 and the pass of the fifth attempt is climb's result, with no no_progress row (A12)"
      - "each attempt gets a new session whose brief is brief(rung, failures, notes), plus the work so far once a failure exists, and whose prompt is that text and the structured-result footer, naming no rung (A12)"
      - "with ladder roles {test-writer: start 2} the first attempt runs on rung 2 (A12)"
      - "two identical failures at rung 1 record a no_progress skip and run the next attempt on the first rung of another model; a third identical failure halts as stuck (A12)"
      - "when every rung is one model the second identical failure halts as stuck with one no_progress halt row (A12)"
      - "a failure carrying agent_dispute moves the next attempt up a rung; a second dispute in a row halts 'two agents in a row dispute the gate', deferrable, without a diagnosis (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/ladder_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for how the ladder climbs"
---
# 04-01 · Ladder: climbing

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How `Ladder.climb` moves between rungs and models is pinned on Ladder alone (A12).

## Do

- `test/chain/presentation/agents/ladder_test.dart`: Ladder
  (`lib/src/chain/presentation/agents/ladder.dart`, constructor :26) from a `RunUnit`'s `ctx`,
  `store`, `ws`, `paths`, `ledger`; `attempts` a `MockLadderAttempt` whose `attempt` stub appends
  a GateOutcome to its `failures` argument and returns null (failed) or a `LadderResult`
  (passed); `arbiter` a `MockArbiter` (`workSoFar`, `diagnose`); `agents` a MockAgentLauncher
  whose `spec` returns real `AgentSpec`s; `gateRunner` a MockGateRunner; `budgetGuard` an
  unstubbed MockBudgetGuard (climb never reads it). Add the missing mocks to `mocks.dart`.
- Read rungs from each `attempt` call's `rung:` argument; read the brief and prompt from the
  brief file the ladder writes (`paths.brief`) and the spec handed to `attempt`.
- Identical failures are GateOutcomes with the same fingerprint; differing ones vary a
  `failure_no` field, as FakeGates does.
- Every case passes on today's code; setups and values come from the cases under **Replaces**.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/agents/ladder_test.dart` unless named:

- "a failed gate climbs the ladder and records the rung that passed" → case 1 (and 04-04)
- "a failed gate is retried by a fresh session with the failure and the work so far" → case 2
- `test/e2e/agents/agent_launcher_test.dart` "the context floor no brief names its rung" → case 2
- "the ladder the test-writer starts at rung 2 when config says so" → case 3
- "the ladder an identical failure twice skips the rest of the model, and the third halts as stuck", "the ladder the attempt after a skip is told nothing changed, and may still pass", "the ladder a gate that always answers alike costs three launches, not eleven" → case 4
- "the ladder with only one model there is nowhere to skip to: stuck at the second identical failure" → case 5
- "a gate dispute from a non-implementer halts when the next rung disputes too, without climbing further", "a gate dispute from a non-implementer climbs on after one dispute and the next agent may still pass" → case 6 (and 04-04)
- `test/e2e/run/halt_reporter_test.dart` "what a halt report carries two disputing agents in a row are quoted in the halt" → case 6 (and 04-05)
