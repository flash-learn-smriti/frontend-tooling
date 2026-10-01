---
title: Resumability
aliases:
  - resumability
  - rollback
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_decisions#W30: Rollback after merge opens a revert PR|W30]]"
---
# Resumability

Requirement 5 of the [[agentic_workflow]]: a run can be cut off at any point and re-running the same command continues from where it stopped.

## Git is the source of truth

Every phase boundary is a commit pushed to the chain branch with trailers:

```
Agent-Topic: paginate_browse_page
Agent-Step: 01-03
Agent-Goal: G1
Agent-Phase: red | red-fix | green | snap | polish | check-fix | done | goal | review | human
Agent-Attempt: 2
Agent-Rung: 3
```

The orchestrator rebuilds state from `git log` trailers alone. That works offline and survives losing the machine, because the branch is on GitHub. The **ledger** (`~/.local/state/agentctl/<topic>/chain-NN.jsonl`, outside the worktree so no agent can edit it) holds only costs and session ids for the current machine; its totals are mirrored to the chain PR at every step and goal end. Before launching an agent, the orchestrator writes a *phase-in-progress* record there (role, rung, and a `--session-id` it generated). A new chain starts with an empty `Agent-Phase: start` commit, because GitHub won't open a PR without one.

```mermaid
flowchart LR
    subgraph github["GitHub (survives the machine)"]
        commits["commits + trailers<br/><i>what is done</i>"]
    end
    subgraph local["this machine only"]
        ledger["ledger JSONL<br/><i>costs, session ids,<br/>phase-in-progress</i>"]
    end
    run(["just chain"]) --> rebuild["rebuild state"]
    commits --> rebuild
    ledger -. "if present" .-> rebuild
    rebuild --> next["first unfinished phase"]
```

## What re-running does

```mermaid
flowchart TD
    start(["just chain TOPIC=… N=NN"]) --> q{"what did preflight find?"}
    q -->|"dirty tree +<br/>in-progress record"| resume["claude -p --resume session-id<br/>same role, same rung: continue"]
    q -->|"dirty tree,<br/>no record"| stop1["stop: commit with<br/>Agent-Phase: human, or discard"]
    q -->|"clean tree, transcript gone"| rerun["rebuild from trailers,<br/>rerun the phase from its last commit"]
    q -->|"halt label present"| human["rerun the phase's gate<br/>after your Agent-Phase: human commit"]
    q -->|"usage limit hit"| sleep["sleep until reset + margin,<br/>resume same session"]
    q -->|"a lower chain or feat-topic moved"| restack{"restack conflict?"}
    restack -- yes --> stop2["halt before anything runs"]
    restack -- no --> rebuild["continue from trailers"]
```

| Interruption | What re-running `just chain` does |
| --- | --- |
| Ctrl-C or crash **mid-agent** (dirty tree, in-progress record exists) | `claude -p --resume <session-id>` with the same role and rung: "you were interrupted; continue". The agent's partial work and context are kept. |
| Machine lost (transcript gone) | Clone or fetch, rebuild state from trailers, rerun the interrupted phase from its last commit. At most one phase is lost. |
| **Usage limit** (Max plan) | The orchestrator detects the limit error, **sleeps until the reset time** plus a small margin, then resumes the same session. No halt. |
| Halt (5 rungs failed, second dispute, budget exceeded, `check` failed) | Label `agent:halted` and a PR comment with the halt report. The in-progress record is cleared. Fix it by hand, commit with trailers `Agent-Topic`, `Agent-Chain`, `Agent-Step: CC-SS` and `Agent-Phase: human`, and rerun. The orchestrator re-runs that phase's gate and continues. A restack conflict stops preflight before anything runs. |
| Dirty tree with **no** in-progress record | Your uncommitted edits. Preflight stops and tells you to commit them with an `Agent-Phase: human` trailer or discard them. |
| Step file edited between runs | Ignored for finished steps. Unfinished steps read the file fresh. |
| `feat-<topic>` or a lower chain moved | Restack: merge it into the chain branch (a started chain waits for the next restack or chain boundary); a conflict halts. Nothing is rebased or force-pushed. |

## Rollback

`just rollback TOPIC=<topic> STEP=<CC-SS>`

```mermaid
flowchart TD
    rb(["just rollback STEP=CC-SS"]) --> m{"chain PR merged?"}
    m -- no --> reset["reset the chain branch to the parent of the step's first commit<br/>force-push with lease, chain branch only"]
    m -- yes --> revert["build a revert of the step's commits<br/>from the retained chain branch<br/>open it as a PR into feat-topic"]
```

- **Before the chain is merged:** it resets the chain branch to the parent of that step's first commit and force-pushes (with lease) the chain branch only.
- **After the merge** ([[workflow_decisions#W30: Rollback after merge opens a revert PR|W30]]): it builds a revert of that step's commits from the retained chain branch and opens it as a PR into `feat-<topic>`.
