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
    step["<b>Step</b><br/>one red → green unit; the unit of rollback<br/>sized to one agent run's budget"]
    phase["<b>Phase</b><br/>deps · red · green · snap · polish, then check<br/>every boundary is a pushed commit"]
    gate["<b>Gate</b><br/>agentctl command, pass/fail JSON"]

    feature -->|"1..n"| chain -->|"1..n"| step -->|"1..n"| phase
    phase -. "decided by" .-> gate
    chain -. "closed by" .-> gate
```

## Terms

| Term | Meaning |
| --- | --- |
| **Feature** | One requested change: an issue, branch `feat-<topic>`, worktree `frontend-wk-<topic>` and one PR into `dev` ([[planning#The spec folder]]). |
| **Task chain** | An ordered series of steps that ends workspace-green, on branch `feat-<topic>--NN` with one sub-issue and one PR; the unit of one run: [[workflow_chain_run]]. |
| **Human chain** | A chain whose steps all carry `runner: human`, done by you, not by `run-chain`: [[planning#Human chains]]. |
| **Step** | One red → green unit in one package; the unit of rollback ([[planning#Step size]]). |
| **Budget** | The hard limits on one agent run, one phase and one chain: [[workflow_ladder#Budgets]]. |
| **Phase** | One stage of a step, from `deps` to `check`, each ending in a pushed commit: [[workflow_phases]]. |
| **Gate** | An `agentctl` command that returns pass/fail as JSON and decides a transition: [[workflow_gates]]. A human may overrule one verdict: [[workflow_resumability]]. |
| **Rung** | One level of the model escalation ladder: [[workflow_ladder#Rungs]]. |
| **Dispute** | An agent's claim that a test, gate or the plan is wrong: [[workflow_disputes]]. |
| **Amendment** | The plan change that follows a dispute ruled `spec_wrong`: [[workflow_amendment]]. |
| **Trusted root** | The detached checkout of the merge-base with `origin/dev` that a self-hosting run executes: [[workflow_self_hosting#Trusted root]]. |
| **green** | Workspace-green: the chain gate passes ([[workflow_gates#chain gate]]). |
| **Golden** | An alchemist image test in `<pkg>/test/goldens/`: a PNG with real text (`linux/`, what you review) and one with text as blocks (`ci/`, what CI checks). |
| **Perf budget** | A performance requirement written as a count (queries, rows, builds, states) and pinned by an ordinary test. Timings are report-only. |
| **Ledger** | The orchestrator's per-chain JSONL log of every agent invocation and gate, kept outside the worktree in `~/.local/state/agentctl/<topic>/`. |

## Worked example

Feature: *Browse page pagination: reduce memory use and UI lag through paginated fetches*.

- **Topic:** `paginate_browse_page`
- **Spec:** `docs/specs/paginate_browse_page/{requirements,plan}.md`
- **Branch:** `feat-paginate_browse_page`
- **Worktree:** `smriti-mono/frontend-wk-paginate_browse_page`
- **Draft PR** into `dev`

Chain 01, *data layer watch functions*, runs on branch `feat-paginate_browse_page--01`. Its
steps: 01-01 pin + implement `watchCards`; 01-02 move the `getCardList` callers in one package
to it; 01-03 the same in the next package; …; then `NoteDAO` and `VariantDAO` the same way. The
chain ends workspace-green.

Step 01-01, one red/green unit:

```mermaid
sequenceDiagram
    autonumber
    participant O as orchestrator
    participant TW as test-writer
    participant IM as implementer
    participant G as gates
    participant GH as git

    Note over O,GH: a step with deps: runs deps first (Agent-Phase: deps)
    O->>TW: brief for 01-01
    TW->>TW: pin watchCards in card_dao_test.dart, stub it (tdd-stub)
    O->>G: agentctl red
    G-->>O: tests compile and fail ✔
    O->>GH: commit + push (Agent-Phase: red)
    O->>IM: turn getCardList into a stream
    O->>G: agentctl green
    G-->>O: tests pass ✔
    O->>GH: commit + push (Agent-Phase: green)
    O->>G: polish
    G-->>O: clean ✔
    O->>GH: commit + push (Agent-Phase: polish)
    O->>G: check
    G-->>O: clean ✔
    O->>GH: commit + push (Agent-Phase: done)
```

After the chain's last step, the chain gate runs every package's tests, lint and diff coverage for the
whole workspace.
