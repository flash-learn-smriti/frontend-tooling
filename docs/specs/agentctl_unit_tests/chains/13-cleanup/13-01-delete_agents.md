---
id: 13-01
title: "Delete the agents end-to-end files"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.81.12
decisions: [D3, D26]
read: []
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents test/e2e"
commit: "test(agentctl): delete the agents end-to-end files"
---
# 13-01 · Delete the agents end-to-end files

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The agents end-to-end files are gone, and every case they held has a named replacement (A25).

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=13-01`.
- In `tool/agentctl/test/e2e/`, `git rm` agents/agent_launcher_test.dart agents/budget_guard_test.dart agents/ladder_test.dart agents/lessons_test.dart.
- Check every row below: each replacement case exists under its step's test file
  (`grep -rF` the name). A missing one is a finding: add it by hand before deleting.
- Remove any `test/e2e/agents/` directory left empty, and any helper in
  `test/support/chain_run_harness.dart` no test uses any more (D26).
- Paste the table below into the PR body, as the record A25 asks for.

## Don't

- Don't delete a smoke file (`test/e2e/*_test.dart` added in 12-03 and 12-04) or a unit test.
- Don't delete a file whose table has a row without a replacement.

## Replaces


### `test/e2e/agents/agent_launcher_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a crash mid-agent resumes the same session on the next run | 03-03 "a runner that throws leaves the launch's in-progress record: key, role, rung, attempt, session and savedAt (A12)"; 04-02 "a warm in-progress record of the key and role resumes its session with the interrupted prompt at the record's rung and attempt before any fresh attempt (A12)" |
| a successful agent that mentions a usage limit does not sleep | 03-03 "a usage-limit error sleeps until the reset plus 90 seconds and relaunches a new session naming the limit; a success that quotes 'usage limit' does not sleep (A12)" |
| a usage limit sleeps until the reset, then starts a fresh session | 03-03 "a usage-limit error sleeps until the reset plus 90 seconds and relaunches a new session naming the limit; a success that quotes 'usage limit' does not sleep (A12)" |
| resuming only while the cache is warm a fixed-model role is resumed or restarted the same way | 03-02 "runFixed over a cold in-progress record of its key and role starts a new session told the earlier one stopped when the previous run ended (A12)"; 03-02 "runFixed over a warm record of its key and role resumes that session with the interrupted prompt, writes no brief and clears the record after (A12)" |
| resuming only while the cache is warm a record 2 minutes old resumes its session | 03-02 "warm is true for a record saved 2 minutes ago and false for one saved 20 minutes ago or with no savedAt, under the default window (A12)"; 04-02 "a warm in-progress record of the key and role resumes its session with the interrupted prompt at the record's rung and attempt before any fresh attempt (A12)" |
| resuming only while the cache is warm a record 20 minutes old starts a new session at the same rung | 03-02 "warm is true for a record saved 2 minutes ago and false for one saved 20 minutes ago or with no savedAt, under the default window (A12)"; 04-02 "a cold record starts a fresh session at the record's rung and attempt, its brief carrying the work so far (A12)" |
| resuming only while the cache is warm a record from before savedAt existed is not resumed | 03-02 "warm is true for a record saved 2 minutes ago and false for one saved 20 minutes ago or with no savedAt, under the default window (A12)" |
| resuming only while the cache is warm the record carries when it was saved | 03-03 "a runner that throws leaves the launch's in-progress record: key, role, rung, attempt, session and savedAt (A12)" |
| resuming only while the cache is warm the window is configurable | 03-02 "warm follows budgets.resumeWithin: a record 20 minutes old is warm under a 30-minute window (A12)" |
| the context floor a diff cut at the cap names the files that were cut off | 04-05 "workSoFar with a diff over the cap says where it was cut and names the files not shown (A12)" |
| the context floor every launch has an inlined list beside its brief | 03-02 "spec for a ladder role takes the rung's model and effort, budgets.maxTurns and runTokens, and points AGENT_CONTEXT_FILE and AGENT_INLINED_FILE at its session's brief and inlined files (A12)" |
| the context floor no brief names its rung | 04-01 "each attempt gets a new session whose brief is brief(rung, failures, notes), plus the work so far once a failure exists, and whose prompt is that text and the structured-result footer, naming no rung (A12)" |
| the context floor the implementer's list names the step file and its tests; the test-writer's no test | `test/orchestrator_units_test.dart` "the context floor the implementer's list is the step file and its frozen tests", "the context floor the test-writer's list holds no test file" |

### `test/e2e/agents/budget_guard_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| per-run budgets a phase stops launching once its token cap is spent | 03-03 "runAgent caps the token limit at what is left of the phase budget, and with nothing left throws tooBig without running (A12)" |
| per-run budgets a retry after a transient error gets only what is left of the phase budget | 03-03 "a 529 outcome after API calls sleeps 30 seconds and relaunches resumed with the token limit capped at what is left (A12)" |
| per-run budgets a run over its budget twice halts as a step too big, without reaching Opus | 03-01 "tooBig is a deferrable Halt 'step too big: <why>' at the step, not exhausted, whose details carry the gate's feedback (A12)"; 04-04 "at budgets.overruns budget_exceeded runs it throws tooBig naming the runs and the run limit (A12)" |
| per-run budgets a session that loaded MCP tools halts the run | 03-03 "a tool_leak outcome throws a Halt naming MCP after one launch (A12)" |
| per-run budgets every launch carries the run token limit | 03-02 "spec for a ladder role takes the rung's model and effort, budgets.maxTurns and runTokens, and points AGENT_CONTEXT_FILE and AGENT_INLINED_FILE at its session's brief and inlined files (A12)"; 03-03 "runAgent caps the token limit at what is left of the phase budget, and with nothing left throws tooBig without running (A12)" |
| per-run budgets system_prompt: replace sends the base prompt and the role's | 03-02 "under system_prompt replace the spec's system prompt is _base.md then the role's prompt; under append it is the role's prompt alone (A12)" |
| per-run budgets the ledger records each run's context and tool calls | 03-03 "runAgent checks the budget first and launches nothing when that throws; otherwise it records a launch row before the run and an agent row with the same launch id, calls, context and tools after (A12)" |
| state files that survive a crash a corrupt disputes file is read as none | 09-05 "disputes of a damaged disputes file is empty (A17)" |
| state files that survive a crash a corrupt review state makes the run redo that review | 09-05 "reviewState is null with no file, and with a damaged one, which is set aside (A17)" |
| state files that survive a crash a damaged bench file is read as none | `test/state_file_test.dart` "readJson a truncated file is quarantined and read as absent" |
| state files that survive a crash a damaged ledger line does not stop the run | `test/orchestrator/ledger_test.dart` "Ledger rows rows skips a half-written last line and counts it in skippedLines (A10)" |
| state files that survive a crash a killed agent is counted by the next run | 03-01 "reconcileLedger gives a launch with a transcript and no agent row one interrupted agent row that spent counts, and a second reconcile adds none (A12)"; 03-03 "runAgent checks the budget first and launches nothing when that throws; otherwise it records a launch row before the run and an agent row with the same launch id, calls, context and tools after (A12)" |
| state files that survive a crash a launch with a transcript and no agent record is counted | 03-01 "reconcileLedger gives a launch with a transcript and no agent row one interrupted agent row that spent counts, and a second reconcile adds none (A12)" |
| state files that survive a crash a launch with an agent record, or no transcript, is left alone | 03-01 "reconcileLedger leaves a launch with an agent row, or with no transcript, alone (A12)" |
| state files that survive a crash a resumed session is charged only what earlier launches did not | 03-01 "a second launch of a session is charged only the transcript usage earlier rows did not cover (A12)" |
| state files that survive a crash an interrupted run is not an overrun | 04-04 "a budget_exceeded attempt below the overrun limit adds agent_budget to the failure and does not halt; an interrupted run is not an overrun (A12)" |
| state files that survive a crash every launch is in the ledger before the agent runs | 03-03 "runAgent checks the budget first and launches nothing when that throws; otherwise it records a launch row before the run and an agent row with the same launch id, calls, context and tools after (A12)" |
| state files that survive a crash reconciling twice counts a launch once | 03-01 "reconcileLedger gives a launch with a transcript and no agent row one interrupted agent row that spent counts, and a second reconcile adds none (A12)" |
| state files that survive a crash the interrupted tokens count against the phase budget | 03-01 "reconcileLedger gives a launch with a transcript and no agent row one interrupted agent row that spent counts, and a second reconcile adds none (A12)"; 03-03 "runAgent caps the token limit at what is left of the phase budget, and with nothing left throws tooBig without running (A12)" |
| the token budget is 10 × the median, from two chains on | 03-01 "tokenBudget is null with one chain on record and 10 times the median, 30000, with chains of 1000, 3000 and 9000 tokens (A12)" |
| the token budget keeps a finished review when it halts before the skeptic | 08-04 "runReview with a saved complete state launches no reviewer and goes on to the skeptic (A15)" |
| the token budget lets the agent that crosses it finish its phase and halts before the next launch | 03-01 "checkBudget throws 'token budget exceeded' once the ledger's usage passes the history budget, and does nothing without history (A12)"; 03-03 "runAgent checks the budget first and launches nothing when that throws; otherwise it records a launch row before the run and an agent row with the same launch id, calls, context and tools after (A12)" |

### `test/e2e/agents/ladder_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a failed gate climbs the ladder and records the rung that passed | 04-01 "differing failures run attempts on rungs 1, 1, 2, 2, 3 and the pass of the fifth attempt is climb's result, with no no_progress row (A12)"; 04-04 "a passing gate records a pass row with key, rung and the last failure's summary, and returns that rung (A12)" |
| a failed gate is retried by a fresh session with the failure and the work so far | 04-01 "each attempt gets a new session whose brief is brief(rung, failures, notes), plus the work so far once a failure exists, and whose prompt is that text and the structured-result footer, naming no rung (A12)"; 04-05 "workSoFar lists the diff stat, the untracked files outside .agent/ and the fenced diff under Work so far (A12)" |
| a gate dispute from a non-implementer climbs on after one dispute and the next agent may still pass | 04-01 "a failure carrying agent_dispute moves the next attempt up a rung; a second dispute in a row halts 'two agents in a row dispute the gate', deferrable, without a diagnosis (A12)"; 04-04 "a non-arbitrated test_dispute whose gate fails adds its summary and notes under agent_dispute and records the agent as the last (A12)" |
| a gate dispute from a non-implementer halts when the next rung disputes too, without climbing further | 04-01 "a failure carrying agent_dispute moves the next attempt up a rung; a second dispute in a row halts 'two agents in a row dispute the gate', deferrable, without a diagnosis (A12)" |
| five failed rungs halt with a report and label the PR | 04-02 "differing failures run two attempts on each of five rungs, diagnose once before rung 5 and pass its notes to rung 5's brief, then throw an exhausted, deferrable 'still fails after the last rung (rung 5)' (A12)"; 09-07 "with a PR, reportHalt comments the report followed by the collapsed telemetry and syncs GitHub as halted at where (A16)" |
| the ladder a gate that always answers alike costs three launches, not eleven | 04-01 "two identical failures at rung 1 record a no_progress skip and run the next attempt on the first rung of another model; a third identical failure halts as stuck (A12)" |
| the ladder a ladder of one rung runs no diagnosis | 04-02 "a role with start 3 and max 3 runs two attempts on rung 3 and never diagnoses (A12)" |
| the ladder a role with max_rung 2 halts after rung 2 | 04-02 "a role with max_rung 2 diagnoses before rung 2, runs rungs 1, 1, 2, 2 and throws exhausted naming rung 2 (A12)" |
| the ladder an identical failure twice skips the rest of the model, and the third halts as stuck | 04-01 "two identical failures at rung 1 record a no_progress skip and run the next attempt on the first rung of another model; a third identical failure halts as stuck (A12)" |
| the ladder failures that differ each time climb every rung, with the diagnosis before the last | 04-02 "differing failures run two attempts on each of five rungs, diagnose once before rung 5 and pass its notes to rung 5's brief, then throw an exhausted, deferrable 'still fails after the last rung (rung 5)' (A12)"; 04-05 "diagnose runs the diagnostician as '<key>/diagnosis' and returns its notes (A12)" |
| the ladder the attempt after a skip is told nothing changed, and may still pass | 04-01 "two identical failures at rung 1 record a no_progress skip and run the next attempt on the first rung of another model; a third identical failure halts as stuck (A12)" |
| the ladder the test-writer starts at rung 2 when config says so | 04-01 "with ladder roles {test-writer: start 2} the first attempt runs on rung 2 (A12)" |
| the ladder with only one model there is nowhere to skip to: stuck at the second identical failure | 04-01 "when every rung is one model the second identical failure halts as stuck with one no_progress halt row (A12)" |

### `test/e2e/agents/lessons_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| lessons a merge agent runs before any lessons file is written | 03-05 "a lessons file over the cap is merged by wrapup/lessons-merge before any file is written (A12)" |
| lessons an entry for an unknown audience is dropped on the ledger, not silently | 03-05 "an entry for an unknown audience is recorded as lesson_dropped naming it, and a known one is appended and returned (A12)" |
| lessons nothing to learn launches no scribe | 03-05 "appendLessons with no dispute, no pass at rung 3 or higher and no confirmed finding returns '' and launches no scribe (A12)" |
