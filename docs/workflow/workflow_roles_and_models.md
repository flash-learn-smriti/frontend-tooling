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
| `test-writer` | ladder | `*/test/**`, stub signatures in `*/lib/**` | red phase and `red-fix` |
| `implementer` | ladder | `*/lib/**`, `.arb` (no `pubspec.yaml`: [[workflow_decisions#W75: The plan owns dependencies and versions|W75]]) | never tests; Stop hook: planned tests must pass |
| `lint-fixer` | ladder | same as implementer, plus tests (the `polish --verify` snapshot rejects any change in their meaning) | only runs if `dart fix` leaves diagnostics |
| `fixer` | ladder | same as implementer, and may add or strengthen tests but never weaken or delete them | red chain gate, `check` fixes, every confirmed review finding (one run each, up to rung 2) |
| `arbiter` | Sonnet, high | nothing (read-only) | one per dispute |
| `spec-reviewer` | Sonnet, high | nothing | review stage 1, one per step with its diff in the brief |
| `quality-reviewer` | Sonnet, high | nothing | review stage 2, once per chain with its diff in the brief |
| `skeptic` | Sonnet, medium | nothing | one per reviewer run, a verdict per finding |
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

It applies per phase and resets at the next phase, or at a human fix commit; the halt names which budget ran out. The rungs are `ladder:` in `tool/agentctl/config.yaml` (five by default, below), and each ladder role has its own start and top rung under `roles:`: the `test-writer` starts at rung 2, the others at rung 1 and end at the last rung. Each rung gets two **fresh** sessions, each followed by that phase's gate; an attempt after a failed one is told the gate's result and the tail of its report, and shown the uncommitted diff, but never resumes the earlier conversation ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]). Every rung has the same turn and token limits (`budgets:` in the same file): a run past `run_tokens` is killed, and a phase that went over budget twice, or spent `phase_tokens`, halts as **step too big** instead of climbing to Opus.

```mermaid
flowchart TD
    r1["<b>Rung 1</b> · Sonnet low<br/>the step context"]
    r2["<b>Rung 2</b> · Sonnet medium<br/>+ the last gate failure and the work so far"]
    r3["<b>Rung 3</b> · Sonnet high<br/>+ the last gate failure and the work so far"]
    r4["<b>Rung 4</b> · Opus medium<br/>+ the last gate failure and the work so far"]
    r5["<b>Rung 5</b> · Opus high<br/>+ reviewer's notes (read-only Opus diagnosis)"]
    ok(["phase passes → next phase, ladder resets"])
    halt(["HALT: label agent:halted + halt report"])

    big(["HALT: step too big"])
    stuck(["HALT: stuck"])
    r1 -- "gate fails ×2<br/>(two fresh sessions)" --> r2
    r2 -- "fails ×2" --> r3
    r3 -- "fails ×2" --> r4
    r4 -- "fails ×2" --> r5
    r5 -- "fails ×2" --> halt
    r1 -- "same failure twice:<br/>skip to the next model" --> r4
    r1 & r2 & r3 & r4 & r5 -- "same failure 3 times,<br/>or twice with no other model left" --> stuck
    r1 & r2 & r3 & r4 & r5 -- "over budget twice" --> big
    r1 & r2 & r3 & r4 & r5 -- "gate passes" --> ok
```

Any laddered agent may return `test_dispute` when the gate can't pass without changing a frozen
test or `tool/`. The implementer's goes to the arbiter. Anyone else's rides on the failed gate
result to the next rung, and a second dispute in a row halts without climbing further: two agents
agreeing that the gate is wrong is cheaper to settle by hand than three more rungs and a diagnosis.

| Rung | Model | Effort | Gets |
| --- | --- | --- | --- |
| 1 | Sonnet | low | the step context |
| 2 | Sonnet | medium | plus the last gate failure (earlier ones as a line each) and the work so far |
| 3 | Sonnet | high | the same |
| 4 | Opus | medium | the same |
| 5 | Opus | high | plus **reviewer's notes**: a read-only Opus diagnosis of why the earlier rungs failed ([[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4\|W31]]) |

### When the gate fails the same way

A failure has a fingerprint: a hash of the gate's verdict without the report path, the gate name and the keys the orchestrator adds (`GateOutcome.fingerprint`). After each failed attempt it is compared with the earlier failures of the phase ([[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing|W68]]):

| The failure is | The orchestrator |
| --- | --- |
| identical to the previous attempt's | skips the rest of that model's rungs and continues at the first rung of another model; the next brief says nothing changed and offers `test_dispute` |
| the same as `stuck_after` (3) failures of this phase, or identical with no other model left | halts as **stuck**, without the diagnosis; a human may [[workflow_resumability|override the gate]] |
| different from the previous attempt's | climbs as before |

The ledger records each skip and stuck halt as a `no_progress` entry. The diagnosis runs only when the climb reaches the role's last rung with failures to diagnose.

The last rung failing halts. The ledger records which rung passed each phase. After a few chains that data, not guesswork, decides whether the default ladder can be shorter and whether more granular step instructions let Sonnet drop to low effort.
