---
title: Branches, worktrees and GitHub
aliases:
  - git and github
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[feature_runbook]]"
  - "[[workflow_chain_run]]"
---
# Branches, worktrees and GitHub

What exists in git and on GitHub for one feature, who creates it and who removes it. Part of the [[agentic_workflow]].

## Branch flow

Each chain is squash-merged into the feature branch by you; the feature branch is merged into `dev` by you.

```mermaid
%%{init: {'gitGraph': {'mainBranchName': 'dev'}}}%%
gitGraph
    commit id: "dev"
    branch feat-topic
    commit id: "plan.md"
    branch feat-topic--01
    commit id: "start"
    commit id: "01-01 done"
    commit id: "G1 goal"
    commit id: "review fixes"
    checkout feat-topic
    merge feat-topic--01 id: "squash: chain 01"
    branch feat-topic--02
    commit id: "02-01 done"
    commit id: "G2 goal"
    checkout feat-topic
    merge feat-topic--02 id: "squash: chain 02"
    checkout dev
    merge feat-topic id: "feature PR"
```

## What is created and by whom

| Thing | Name / location | Created by | Removed by |
| --- | --- | --- | --- |
| Worktree | `smriti-mono/frontend-wk-<topic>` (sibling of `frontend`) | `feature-start` | `feature-finish` |
| Feature branch | `feat-<topic>`, from `dev` | `feature-start` | `feature-finish` (after you merge into `dev`) |
| Chain branch | `feat-<topic>--NN`, from `feat-<topic>` | chain preflight | `feature-finish`. Kept until then for rollback. |
| Feature issue | existing issue `#<n>` | you | `feature-finish` closes it |
| Chain sub-issue | one per chain, child of `#<n>` | `publish-plan` | preflight of the next chain, or `feature-finish` |
| Feature PR | `feat-<topic>` → `dev`, draft at first | `publish-plan` | **you merge it** |
| Chain PR | `feat-<topic>--NN` → `feat-<topic>`, draft at chain start | chain preflight | **you merge it (squash)**. Merging is acceptance. |
| Spec-defect issue | label `spec-defect`, sub-issue of `#<n>`, assigned to you | orchestrator, when the arbiter rules the spec wrong | you |

## Rules

- `smriti-mono/.gitignore` ignores `*-wk-*/`.
- **Only the orchestrator runs git and `gh`.** Agents have no git write access, no `gh` and no network access to GitHub.
- **Closing keywords don't fire here.** `Closes #x` only auto-closes on merge into the default branch (`main`), and our PRs target `feat-*` and `dev`. The orchestrator closes issues itself.
- **You can't approve your own PR**, and every PR is opened as you. So acceptance is the merge itself, not a review approval.
- Review findings are posted as a `COMMENT` review with inline comments on the exact lines.
- **Labels:** `agent:running`, `agent:halted`, `agent:ready`, `spec-defect`.
- CI runs only on PRs into `main` because of GitHub plan limits. Green is proven locally by the gates. Extending CI to `dev` waits for a paid plan.

### Chain label lifecycle

```mermaid
stateDiagram-v2
    direction LR
    [*] --> running: preflight opens the draft PR
    running --> halted: rungs exhausted, second dispute, budget or check failed
    halted --> running: you fix it (Agent-Phase: human) and rerun
    running --> ready: wrap-up marks the PR ready
    ready --> [*]: you merge (acceptance)
```

States are the labels `agent:running`, `agent:halted` and `agent:ready`.

## Issue and PR bodies

Every body is rendered from a template in `tool/agentctl/templates/`. Structure and facts come from the script. Haiku writes only the narrative placeholders (the "what changed and why" paragraph), from data the script passes in.

- **Feature PR:** references (`requirements.md`, `plan.md` links on `feat-<topic>`), then the chain checklist with each chain's PR link and state. Ticked by the orchestrator.
- **Chain sub-issue:** chain goal, links to the chain directory and each step file, the goals table and the acceptance examples it covers.
- **Chain PR:**
  - goals and steps checklist, ticked as step commits land
  - gate results
  - goldens the chain rendered, linked; you review them in **Files changed**
  - benchmark table against the baselines (report-only)
  - review outcome: confirmed and refuted findings
  - arbiter rulings
  - cost table
  - lessons added

The template list is in [[workflow_reporting_and_docs#Templates]].
