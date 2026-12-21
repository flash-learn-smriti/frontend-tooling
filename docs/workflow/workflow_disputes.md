---
title: Disputes
aliases:
  - disputes
  - test dispute
  - gate dispute
  - arbiter
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_ladder]]"
  - "[[workflow_gates]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_amendment]]"
  - "[[workflow_decisions#W66: The red gate rejects tests that pass or fail on their setup|W66]]"
---
# Disputes

A dispute is an agent's claim that it cannot honestly pass a gate without changing a frozen test or a path it may not write, returned as `test_dispute` instead of working around the test. It sits inside a step's [[workflow_phases|phases]]: the implementer disputes in green, the test-writer in red, the fixer at check. Part of the [[agentic_workflow]]. The [[workflow_roles_and_models#arbiter|arbiter]] rules on the disputes that reach it.

## Test disputes

The implementer returns `test_dispute` when a test it must make pass looks wrong. The arbiter rules from the spec only, in this order of authority: Decisions > acceptance examples > step text. Its verdict is one of three:

```mermaid
flowchart TD
    d["implementer returns <b>test_dispute</b>"]
    over{"over<br/>disputes_per_step<br/>in this step?<br/>(implementer_wrong<br/>not counted)"}
    a{"arbiter rules"}
    tw["<b>Test wrong</b><br/>test-writer fixes only what the ruling says<br/>commit Agent-Phase: red-fix"]
    im["<b>Implementer wrong</b><br/>green continues with the ruling attached"]
    sp["<b>Spec wrong</b><br/>plan-amender amends the step"]
    ok{"amended?"}
    rf["red-fix, then green continues"]
    halt(["HALT: spec-defect issue"])
    green["green continues"]

    d --> over
    over -- yes --> halt
    over -- no --> a
    a --> tw --> green
    a --> im --> green
    a --> sp --> ok
    ok -- yes --> rf
    ok -- no --> halt
```

- **Test wrong:** the test-writer fixes only what the ruling says, committed as a `red-fix`, and green continues.
- **Implementer wrong:** green continues with the ruling in its brief.
- **Spec wrong:** the plan-amender amends the step and the step continues as after *test wrong*, with a red-fix. If the amendment is refused, the orchestrator opens a spec-defect issue (what is wrong, quotes from the spec and the test, the ruling, the step link) and halts: [[workflow_amendment#Refusal]].

## Gate disputes

The test-writer at red and the fixer at check are arbitrated too (`GateDisputes.settle`, `Arbiter.arbitrateGate`, `arbitrated: true`). The implementer at green is a gate dispute when its last failed attempt failed on a diff verdict (`outside_files`, `forbidden`, `postconditions`, `stub_drift`, `outside_tests`), or when a fresh green run at dispute time does; otherwise the dispute is a test dispute, whatever file it names. Green gate disputes get no red-fix. The arbiter rules from the gate's own result. `spec_wrong` goes through the [[workflow_amendment|amendment]] with no red-fix (typically the forgotten cases in `passes_at_red:` or the forgotten file in `files:`), and the gate runs again on the amended step before any agent; any other verdict goes back to the ladder as the next rung's brief. A gate dispute past `disputes_per_step` halts, and a human may [[workflow_resumability|override the gate]].

## Other disputes

Only the lint-fixer, the chain-gate fixers, the review fixers and red-fix are not arbitrated by the dispute settle above. Their `test_dispute` rides on the failed gate result to the next rung (`Ladder.disputeKey`), and a second one in a row halts, except at polish: there the second dispute in a row runs the arbiter once (`Ladder.climb`'s `settleDispute`), and a `defer` ruling (the diagnostic comes from code frozen by the step's tests or a later step's work) records a `deferred` ledger row (`stage: polish`, `rule`, `file`, `reason`) and lets the step continue, while any other ruling halts. The chain gate fixer's brief lists every deferred polish item under "Deferred polish items" so each is resolved before the chain finishes. How the ladder climbs after one is in [[workflow_ladder#Attempts]]. A review fixer's halt is deferred to the reviewer instead of stopping the chain ([[workflow_review#Deferral]]).

## Limits

- `disputes_per_step` in `config.yaml` bounds the arbitrated disputes of one step, and counts test and gate disputes together, except those ruled `implementer_wrong`. The one past it halts.
- Before the arbiter launches, the orchestrator runs `agentctl t` on the disputed test (the step's test files when the dispute names none, or a file the step does not own) and puts the verdict in the brief under "What the disputed test does now". The arbiter gets that output and cannot run tests.
- A second `spec_wrong` in a step, and a refused amendment, halt with the spec-defect issue ([[workflow_amendment#Limits]]).

## In the code

- `Arbiter` in `chain/presentation/agents/arbiter.dart`: `arbitrateGate` rules on red, check and green diff disputes.
- `GateDisputes.settle` counts, rules and records a red or check dispute; `SpecDisputes.amend` acts on `spec_wrong`.
- `Ladder.disputeKey` carries a non-arbitrated dispute on the failed gate result; `disputes_per_step` is a `budgets:` key.

## Why

- The arbiter stays, ruling from the spec alone ([[workflow_decisions#W17: Keep the arbiter; one dispute per step|W17]]).
- A step gets more than one arbitrated dispute because its tests can hold a second, different flaw that needs only another red-fix; the arbiter gets the test run because it was ruling on failures it could not see ([[workflow_decisions#W66: The red gate rejects tests that pass or fail on their setup|W66]]).
- Red and check disputes are arbitrated because the first agent to dispute a check gate usually named the exact plan fix, and the ladder still climbed to Opus before halting (amend spec D19).
