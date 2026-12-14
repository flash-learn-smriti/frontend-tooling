---
title: The ladder and budgets
aliases:
  - ladder
  - escalation ladder
  - budgets
  - rung
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_phases]]"
  - "[[workflow_gates]]"
  - "[[workflow_enforcement]]"
  - "[[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing|W68]]"
---
# The ladder and budgets

How a failing phase climbs to a stronger model, when it stops climbing, and the budgets that bound the run. Part of the [[agentic_workflow]]; requirement 3 (cost) is why a phase starts low and earns its way up. After an agent finishes, the orchestrator runs the phase's [[workflow_gates|gate]]; if the gate fails, the same [[workflow_roles_and_models|role]] runs again, on the next attempt or the next rung. The ladder applies per phase and resets at the next phase, or at a human fix commit.

## Rungs

The rungs are `ladder:` in `tool/agentctl/config.yaml`, rung 1 first. The shape is Haiku medium → Sonnet low → medium → high → Opus medium → Opus high ([[workflow_decisions#W77: A Haiku rung under the ladder; Opus only where it ever passed|W77]]). Only the roles that write code climb it (`test-writer`, `implementer`, `lint-fixer`, `fixer`); the judging and text roles stay on a fixed model. With no `ladder:` key the code falls back to the older five rungs without Haiku.

| Rung | Model | Effort | Gets |
| --- | --- | --- | --- |
| 1 | Haiku | medium | the step context |
| 2 | Sonnet | low | plus the last gate failure (earlier ones as a line each) and the work so far |
| 3 | Sonnet | medium | the same |
| 4 | Sonnet | high | the same |
| 5 | Opus | medium | the same |
| 6 | Opus | high | the same |

A role's last rung also gets **reviewer's notes**: a read-only Opus diagnosis of why its earlier rungs failed ([[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4\|W31]]).

```mermaid
flowchart TD
    r1["<b>Rung 1</b> · Haiku medium"]
    r2["<b>Rung 2</b> · Sonnet low"]
    r3["<b>Rung 3</b> · Sonnet medium"]
    r4["<b>Rung 4</b> · Sonnet high"]
    r5["<b>Rung 5</b> · Opus medium"]
    r6["<b>Rung 6</b> · Opus high"]
    ok(["phase passes → next phase, ladder resets"])
    halt(["HALT: label agent:halted + halt report"])
    big(["HALT: step too big"])
    stuck(["HALT: stuck"])
    r1 -- "attempts spent" --> r2
    r2 -- "attempts spent" --> r3
    r3 -- "attempts spent" --> r4
    r4 -- "attempts spent" --> r5
    r5 -- "attempts spent" --> r6
    r1 -- "identical failure:<br/>skip to the next model" --> r2
    r2 -- "identical failure:<br/>skip to the next model" --> r5
    r6 -- "attempts spent" --> halt
    r1 & r2 & r3 & r4 & r5 & r6 -- "same failure too often,<br/>or no other model left" --> stuck
    r1 & r2 & r3 & r4 & r5 & r6 -- "over budget" --> big
    r1 & r2 & r3 & r4 & r5 & r6 -- "gate passes" --> ok
```

A role's own last rung (its `max_rung`) failing halts the same way.

The last rung failing halts, with `exhausted` set so a human may [[workflow_resumability|override the gate]]. The ledger records which rung passed each phase; after a few chains that data, not guesswork, decides whether the default ladder can be shorter.

## Start rungs

Each ladder role has its own start and top rung under `roles:` in the same file (`start_rung`, `max_rung`); a role with no entry starts at rung 1 and ends at the last rung.

| Role | Rungs | Why |
| --- | --- | --- |
| `lint-fixer` | 1–4 | mechanical; Opus never passed one |
| `implementer` | 1–6 | Haiku is a trial (W77); the only role Opus has rescued |
| `fixer` | 2–4 | Opus passed 2 of 33, mostly disputes |
| `test-writer` | 3–4 | Sonnet low wrote wrong tests ([[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing\|W68]]); Opus passed none |

A review fix is capped lower (`review_max_rung`, Sonnet medium), and a finding it cannot fix by then is deferred ([[workflow_review#Fixes]]).

## Attempts

Each rung gets `attempts_per_rung` **fresh** sessions, each followed by the phase's gate. An attempt after a failed one is told the gate's result and the tail of its report, and is shown the uncommitted diff, but never resumes the earlier conversation ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]). Every rung has the same `max_turns`.

After a dispute or an `agent_blocked` result the ladder climbs after one attempt, not the full count: more of the same model will not help (`disputeOrClimb`). A second dispute in a row, with no other result between, halts without climbing further unless the caller passes `settleDispute` and it returns a result (polish defers the diagnostic, [[workflow_disputes#Other disputes]]), as a gate two agents agree is wrong is cheaper to settle by hand than the rest of the ladder. This halt is overridable and deferrable. Which dispute goes to the arbiter and what it rules is in [[workflow_disputes]].

## Same failure

A failure has a fingerprint: a hash of the gate's verdict without the report path, the gate name and the keys the orchestrator adds (`GateOutcome.fingerprint`). After each failed attempt it is compared with the earlier failures of the phase (`Ladder.noProgress`, [[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing|W68]]):

| The failure is | The orchestrator |
| --- | --- |
| identical to the previous attempt's | skips the rest of that model's rungs and continues at the first rung of another model; the next brief says nothing changed and offers `test_dispute` |
| the same as `stuck_after` failures of this phase, or identical with no other model left | halts as **stuck**, without the diagnosis; a human may [[workflow_resumability|override the gate]] |
| different from the previous attempt's | climbs as before |

The ledger records each skip and stuck halt as a `no_progress` entry.

## Diagnosis

The diagnosis runs only when the climb reaches the role's last rung with failures to diagnose, and only if that rung is not also the first. A read-only Opus `diagnostician` reads the failures and its notes go into the last rung's brief (`Arbiter.diagnose`). A stuck halt skips it.

## Budgets

The `budgets:` block in `tool/agentctl/config.yaml` bounds the run; each value is there, not here ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]).

- `run_tokens`: one `claude -p` launch. The orchestrator sums each API call's usage from the stream and kills a run past it. Only a run stopped here counts as an overrun; `overruns` of them halt the phase as **step too big**.
- `phase_tokens`: every launch of one unit of work. A phase that spends it halts as **step too big**, naming the budget that ran out, and the fix is to re-plan the step smaller. A human fix commit restarts the phase budget. Cache-read tokens count at `cache_read_weight` toward it; the ledger keeps raw totals.
- `review_tokens`: the same cap for the review roles (`spec-reviewer`, `quality-reviewer`, `skeptic`), kept apart from `phase_tokens`. A reviewer killed at `run_tokens` is relaunched once at the next rung; killed again, it halts as **step too big**.
- The chain budget: a multiple of the median token total of earlier finished chains. It is unset until enough chains have finished. Exceeding it halts before the next agent launches, so the agent that crossed it still has its gate run and its work committed (`BudgetGuard.checkBudget`).
- The watchdog ([[workflow_decisions#W62: A watchdog kills hangs; one run per topic and machine|W62]]) bounds time: `agent_idle_minutes` (no stream line), `agent_max_minutes` (one launch), `step_gate_minutes` (the step gates) and `workspace_gate_minutes` (`chain-gate`, `bench`). It kills the whole process group and records `kind: watchdog` in the ledger; the usage-limit sleep is exempt. What a hang does next is in [[workflow_resumability]].

## In the code

- `Ladder` in `chain/presentation/agents/ladder.dart`: `disputeOrClimb`, `noProgress`, the attempt loop and the final `exhausted` halt. `LadderConfig` in `chain/domain/entities/ladder_config.dart` reads `ladder:` and `roles:`.
- `GateOutcome.fingerprint` is the failure's identity; `Arbiter.diagnose` launches the diagnostician.
- `BudgetGuard` holds the phase and chain budgets; `Budgets` the `budgets:` keys.

## Why

- A phase earns its model: [[workflow_decisions#W13: Five-rung escalation ladder per phase|W13]] set the ladder, [[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4|W31]] the diagnosis, [[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]] fresh retries and hard budgets, [[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing|W68]] the same-failure rule, [[workflow_decisions#W77: A Haiku rung under the ladder; Opus only where it ever passed|W77]] the Haiku rung and the per-role caps.
