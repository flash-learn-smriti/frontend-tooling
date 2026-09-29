---
title: Workflow terminology
aliases:
  - terminology
  - workflow glossary
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
---
# Workflow terminology

The words the [[agentic_workflow]] uses, from the biggest unit to the smallest, with one worked example.

## How the units nest

```mermaid
flowchart TD
    feature["<b>Feature</b><br/>one issue, one branch, one PR into dev"]
    chain["<b>Task chain</b><br/>one sub-issue, one PR into the feature branch<br/>the unit of one autonomous run"]
    goal["<b>Goal</b><br/>ends workspace-green"]
    step["<b>Step</b><br/>one red → green unit; the unit of rollback"]
    phase["<b>Phase</b><br/>red · green · snap · polish · check<br/>every boundary is a pushed commit"]
    gate["<b>Gate</b><br/>agentctl command, pass/fail JSON"]

    feature -->|"1..n"| chain -->|"1..n"| goal -->|"1..n"| step -->|"3..5"| phase
    phase -. "decided by" .-> gate
    goal -. "closed by" .-> gate
    chain -. "closed by" .-> gate
```

## Terms

| Term | Meaning |
| --- | --- |
| **Feature** | One requested change. Backed by a GitHub issue plus `docs/specs/<topic>/requirements.md` and `plan.md`. Lives on branch `feat-<topic>` in worktree `frontend-wk-<topic>`. One PR into `dev`. |
| **Task chain** | An ordered series of goals. Branch `feat-<topic>--NN`, one GitHub sub-issue and one PR into `feat-<topic>`. The unit of one autonomous run. |
| **Goal** | An ordered group of steps that ends **workspace-green**: every package's tests, lint and format pass. Usually centred on one main file. Declared in `plan.md`; each step names its goal with `goal:`. |
| **Step** | One red → green unit touching one place. One step file `docs/specs/<topic>/chains/NN-slug/CC-SS-slug.md`. The unit of rollback. |
| **Phase** | One stage of a step: `red`, `green`, `snap` (only with `goldens:`), `polish` or `check`. Every phase boundary is a commit that is pushed. |
| **Gate** | An `agentctl` command that returns pass/fail as JSON. The only thing that decides a transition. |
| **Rung** | One level of the model escalation ladder ([[workflow_roles_and_models#Escalation ladder]]). |
| **green** | All tests pass, no analyzer or boundary errors, no formatting diff, diff coverage met. |
| **Golden** | An alchemist image test in `<pkg>/test/goldens/`: a PNG with real text (`linux/`, what you review) and one with text as blocks (`ci/`, what CI checks). |
| **Perf budget** | A performance requirement written as a count (queries, rows, builds, states) and pinned by an ordinary test. Timings are report-only. |
| **Ledger** | The orchestrator's per-chain JSONL log of every agent invocation and gate: session id, role, rung, tokens, cost and result. Kept outside the worktree, in `~/.local/state/agentctl/<topic>/`. |

## Worked example

Feature: *Browse page pagination: reduce memory use and UI lag through paginated fetches*.

- **Topic:** `paginate_browse_page`
- **Spec:** `docs/specs/paginate_browse_page/{requirements,plan}.md`
- **Branch:** `feat-paginate_browse_page`
- **Worktree:** `smriti-mono/frontend-wk-paginate_browse_page`
- **Draft PR** into `dev`

Chain 01, *data layer watch functions*, runs on branch `feat-paginate_browse_page--01`. Its goals:

| Goal | Steps | Green at the end |
| --- | --- | --- |
| G1 `CardDAO` watches a card list | 01-01 pin + implement `watchCards`; 01-02 remove `getCardList` callers | whole workspace |
| G2 `NoteDAO` watches a note list | 01-03 … | whole workspace |
| G3 `VariantDAO` watches a variant list | 01-04 … | whole workspace |

Step 01-01, one red/green unit:

```mermaid
sequenceDiagram
    autonumber
    participant O as orchestrator
    participant TW as test-writer
    participant IM as implementer
    participant G as gates
    participant GH as git

    O->>TW: brief for 01-01
    TW->>TW: pin watchCards in card_dao_test.dart, stub it (tdd-stub)
    O->>G: agentctl red
    G-->>O: tests compile and fail ✔
    O->>GH: commit + push (Agent-Phase: red)
    O->>IM: turn getCardList into a stream
    O->>G: agentctl green
    G-->>O: tests pass ✔
    O->>GH: commit + push (Agent-Phase: green)
    O->>G: polish, then check
    G-->>O: clean ✔
    O->>GH: commit + push (Agent-Phase: done)
```

After 01-02, the G1 goal gate runs `just test`, lint and diff coverage for the whole workspace.
