---
title: The chain run
aliases:
  - chain run
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_resumability]]"
  - "[[planning]]"
---
# The chain run

`just chain TOPIC=<topic> N=NN` → `agentctl run-chain <topic> <NN>`. One run is one chain. Part of the [[agentic_workflow]].

```mermaid
flowchart TD
    pre["<b>Preflight</b><br/>plan-check · restack · stack check · branch · draft PR · rebuild state"]
    subgraph steps["for each step"]
        s["deps? → red → green → snap? → polish → check"]
    end
    cg{"<b>chain gate</b><br/>test · lint · format · diff coverage ≥ 90 %"}
    fx1["fixer (ladder)"]
    bench["<b>bench</b><br/>report-only timings"]
    subgraph st1["stage 1 · spec compliance"]
        r1["reviewers → skeptic → comments → fixers"] --> g1["chain gate if a fix landed → review commit"]
    end
    subgraph st2["stage 2 · code quality"]
        r2["reviewers → skeptic → comments → fixers"] --> g2["chain gate if a fix landed → review commit"]
    end
    wrap["<b>wrap-up</b><br/>progress · lessons · run notes · PR body · mark ready"]
    you(["you review and merge"])

    pre --> s -- "last step done" --> cg
    cg -- red --> fx1 --> cg
    cg -- green --> bench --> r1
    g1 --> r2
    g2 --> wrap --> you
```

## Preflight

1. `plan-check` the topic. Preflight refuses a chain whose steps are run by hand ([[planning#Human chains]]).
2. **Restack** ([[workflow_git_and_github#Restack]]): fetch, then merged chains are merged up, hand fixes on a lower chain are merged into the chains above it, and the PRs above a merged chain are retargeted; nothing is rebased or force-pushed. **A conflict, a squash-merged, closed or out-of-order lower chain halts the run**; agents never resolve conflicts. A chain that has already started gets no merge mid-run, only its PR retarget. Closes the sub-issue of every merged chain. If the restack changed agentctl's own code, agentctl exits with code 75 and `just chain` and `just feature-run` start it once more, so the new code runs the chain.
3. **Stack check.** For `NN > 01`, the chain PR for `NN-1` must be ready (open, not draft) or merged. If it isn't, **stop** and print its URL.
4. Create `feat-<topic>--NN` from `origin/feat-<topic>--(NN-1)` while that chain is unmerged (else from `origin/feat-<topic>`), or switch to it if it exists, and commit `chore(<topic>): start chain NN` if the branch holds no commit yet.
5. Resolve the chain's dependencies ([[workflow_dependencies]]), then open the draft chain PR if it doesn't exist yet, and label it `agent:running`. Finding or opening the PR, posting a review, filing a spec-defect issue and marking the PR ready are **critical** GitHub writes: retried for `infra_retry_minutes`, then an infrastructure halt (exit 3). Everything else GitHub shows (body, labels, checklist, card) is display and never stops a run ([[workflow_resumability]]).
6. **Reconstruct state from git trailers** (see [[workflow_resumability]]) and pick up at the first unfinished phase.

## Per step

The phases of a step, who runs each one and what each commits are in [[workflow_phases]]; a failing phase climbs the [[workflow_ladder]], and disputes are in [[workflow_disputes]]. A halt names what the last agent said beside the gate's JSON, and a gate-verdict halt can be overruled once by a human ([[workflow_resumability]]).

## Chain gate, review and wrap-up

After the last step the orchestrator runs the chain gate and the report-only bench ([[workflow_gates#chain gate]], [[workflow_gates#bench]]). A red chain gate goes to a fixer on the ladder; under self hosting it runs more ([[workflow_self_hosting#Chain gate]]). The review, its skeptic, fixes and deferrals are in [[workflow_review]]. Then wrap-up:

- Update the Progress table in `requirements.md`; on the last chain also record the actuals ([[workflow_reporting_and_docs#Estimates and the drift report]]).
- Haiku appends lessons (see [[workflow_reporting_and_docs#Lessons log]]).
- Write the run notes: the chain's cost and one note per failure, under `specs/<topic>/runs/` (see [[workflow_reporting_and_docs#Run notes]]).
- Commit these as `docs(<topic>): chain NN wrap-up`, then render the final chain PR body with the cost report and, when the review deferred anything, a **Deferred findings** table (id, title, file, reason).
- Mark the PR ready, set label `agent:ready` (plus `agent:deferred` when the table is not empty), and tick the chain in the feature PR.
- Once every chain's PR is ready or merged, mark the feature PR ready, move the card to In review and comment the drift report. `feature-run` does the same when it finds every chain ready and the feature PR still a draft (a last chain run by hand).
- **The run ends. You review and merge.**
