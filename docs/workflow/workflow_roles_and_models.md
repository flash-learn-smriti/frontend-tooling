---
title: Roles and models
aliases:
  - roles
  - escalation ladder
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4|W31]]"
---
# Roles and models

Which agent does what, on which model, and how a failing phase escalates. Part of the [[agentic_workflow]]; requirement 3 (cost) drives every choice here.

## Roles

| Role | Model | Writes | Notes |
| --- | --- | --- | --- |
| `test-writer` | ladder | `*/test/**`, stub signatures in `*/lib/**` | red phase and correctness-finding pins |
| `implementer` | ladder | `*/lib/**`, `.arb`, `pubspec.yaml` | never tests; Stop hook: planned tests must pass |
| `lint-fixer` | ladder | same as implementer, plus tests (the `polish --verify` snapshot rejects any change in their meaning) | only runs if `dart fix` leaves diagnostics |
| `fixer` | ladder | same as implementer, and may add or strengthen tests but never weaken or delete them | red goal/chain gate, convention findings |
| `arbiter` | Sonnet, high | nothing (read-only) | one per dispute |
| `spec-reviewer` | Sonnet, high | nothing | review stage 1, one per step with its diff in the brief |
| `quality-reviewer` | Sonnet, high | nothing | review stage 2, once per chain with its diff in the brief |
| `skeptic` | Sonnet, medium | nothing | one per finding |
| `scribe` | Haiku, low | nothing (returns text) | PR narrative, lessons entries |
| `planner` (`/plan-feature`) | Opus, high | `docs/specs/<topic>/**` | interactive, with you; not part of the run |

## Who runs where

```mermaid
flowchart LR
    subgraph attended["you are present"]
        planner["planner<br/>Opus · high"]
    end
    subgraph write["write code (ladder)"]
        tw["test-writer"]
        im["implementer"]
        lf["lint-fixer"]
        fx["fixer"]
    end
    subgraph read["read-only judgement"]
        ar["arbiter · Sonnet"]
        sr["spec-reviewer · Sonnet"]
        qr["quality-reviewer · Sonnet"]
        sk["skeptic · Sonnet"]
    end
    subgraph cheap["text only"]
        sc["scribe · Haiku"]
    end
    subgraph code["no model at all"]
        gates["gates · snap · check · bench"]
    end
```

## Escalation ladder

It applies per phase and resets at the next phase. There are at most 5 attempts (rungs). Each rung is one agent run followed by that phase's gate; while the gate fails, the orchestrator resumes the **same session** with the gate's result, up to twice, before moving to the next rung (the replacement for the Stop hook, see [[workflow_sandbox_findings]] finding 10).

```mermaid
flowchart TD
    r1["<b>Rung 1</b> · Sonnet low<br/>the step context"]
    r2["<b>Rung 2</b> · Sonnet medium<br/>+ previous gate failure JSON"]
    r3["<b>Rung 3</b> · Sonnet high<br/>+ all previous failures"]
    r4["<b>Rung 4</b> · Opus medium<br/>+ all previous failures"]
    r5["<b>Rung 5</b> · Opus high<br/>+ reviewer's notes (read-only Opus diagnosis)"]
    ok(["phase passes → next phase, ladder resets"])
    halt(["HALT: label agent:halted + halt report"])

    r1 -- "gate fails ×3<br/>(run + 2 same-session resumes)" --> r2
    r2 -- "fails" --> r3
    r3 -- "fails" --> r4
    r4 -- "fails" --> r5
    r5 -- "fails" --> halt
    r1 & r2 & r3 & r4 & r5 -- "gate passes" --> ok
```

Any laddered agent may return `test_dispute` when the gate can't pass without changing a frozen
test or `tool/`. The implementer's goes to the arbiter. Anyone else's rides on the failed gate
result to the next rung, and a second dispute in a row halts without climbing further: two agents
agreeing that the gate is wrong is cheaper to settle by hand than three more rungs and a diagnosis.

| Rung | Model | Effort | Gets |
| --- | --- | --- | --- |
| 1 | Sonnet | low | the step context |
| 2 | Sonnet | medium | plus the previous gate's failure JSON |
| 3 | Sonnet | high | plus all previous failures |
| 4 | Opus | medium | plus all previous failures |
| 5 | Opus | high | plus **reviewer's notes**: a read-only Opus diagnosis of why rungs 1–4 failed ([[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4\|W31]]) |

A fifth failure halts. The ledger records which rung passed each phase. After a few chains that data, not guesswork, decides whether rung 1 is the right default and whether more granular step instructions let Sonnet drop to low effort.
