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

Each chain branches from the previous chain's branch while that chain is unmerged, so chains stack. You merge the chain PRs into the feature branch with a **merge commit**, bottom-up; the feature branch is merged into `dev` by you.

```mermaid
%%{init: {'gitGraph': {'mainBranchName': 'dev'}}}%%
gitGraph
    commit id: "dev"
    branch feat-topic
    commit id: "plan.md"
    branch feat-topic--01
    commit id: "01 start"
    commit id: "01 chain gate"
    branch feat-topic--02
    commit id: "02 start"
    commit id: "02 chain gate"
    checkout feat-topic--01
    commit id: "hand fix"
    checkout feat-topic--02
    merge feat-topic--01 id: "restack"
    checkout feat-topic
    merge feat-topic--01 id: "merge chain 01"
    checkout feat-topic--02
    merge feat-topic id: "restack after merge"
    checkout feat-topic
    merge feat-topic--02 id: "merge chain 02"
    checkout dev
    merge feat-topic id: "feature PR"
```

## What is created and by whom

| Thing | Name / location | Created by | Removed by |
| --- | --- | --- | --- |
| Worktree | `smriti-mono/frontend-wk-<topic>` (sibling of `frontend`) | `feature-start` | `feature-finish` |
| Feature branch | `feat-<topic>`, from `dev` | `feature-start` | `feature-finish` (after you merge into `dev`) |
| Chain branch | `feat-<topic>--NN`, from `feat-<topic>--(NN-1)` while that chain is unmerged, else from `feat-<topic>` | chain preflight | `feature-finish`. Kept until then for rollback. |
| Feature issue | existing issue `#<n>` | you | `feature-finish` closes it |
| Chain sub-issue | one per chain, child of `#<n>` | `publish-plan` | preflight of the next chain, or `feature-finish` |
| Feature PR | `feat-<topic>` → `dev`, draft until every chain's PR is ready, then ready: the bottom of the stack, reviewed first | `publish-plan` | **you merge it, last** |
| Chain PR | `feat-<topic>--NN` → `feat-<topic>--(NN-1)` while that chain is unmerged (chain 01 → `feat-<topic>`), draft at chain start; `restack` retargets it to `feat-<topic>` once the chain below merges | chain preflight | **you merge it, with a merge commit, bottom-up**. Merging is acceptance. |
| Spec-defect issue | label `spec-defect`, sub-issue of `#<n>`, assigned to you | orchestrator, when the arbiter rules the spec wrong; also opened, labelled `amended`, when the plan-amender amends the step ([[workflow_amendment]]) | you |

## Restack

Chain PRs are merged with a **merge commit**, bottom-up. Never squash: a squashed lower chain no longer contains its own commits, so the chains above cannot be carried over it.

`restack` runs at every chain preflight and as `just restack TOPIC=<topic>`. For each consecutive pair, lower → upper:

- lower merged → retarget the upper PR to `feat-<topic>` and merge `origin/feat-<topic>` into the upper branch;
- lower has commits the upper lacks (a hand fix) → merge the lower branch into the upper one;
- pushes are fast-forward only, history is never rewritten.

It halts, pushing nothing, when the lower chain was squash-merged, was closed unmerged, or was merged after the chain above it, and when a merge conflicts (resolve it by hand with an `Agent-Phase: human` commit, then re-run). A chain that has already started gets its PR retargeted but no merge mid-run; the merge lands at the next `just restack` or chain boundary.

## Board

The **Smriti** GitHub project (a user project; `tool/agentctl/config.yaml` names it). Its items are **issues only**: the **feature issue** and every **chain sub-issue**. PRs stay off the board — each links to its issue (below), so the card leads to it. Every write adds the issue to the board first if it isn't there. Only the commands below move a Status; a halt changes nothing.

| When | Feature issue | Chain sub-issue |
| --- | --- | --- |
| `publish-milestone` adds a new item | Backlog | — |
| `feature-start` | Draft | — |
| `publish-plan` | Ready | Ready (status from its chain PR's state on a re-run) |
| a chain preflight | In progress | In progress |
| that chain's wrap-up marks its PR ready | — | In review |
| wrap-up, once every chain's PR is ready or merged (or `feature-run`, when it finds them so and the feature PR still a draft) | In review | — |
| `restack` finds the chain PR merged | — | Done (and closes the sub-issue) |
| `feature-finish` | Done | Done |

The board's own workflows (auto-add sub-issues, item closed, PR merged) agree with this table; agentctl doesn't rely on them.

- **Linked PRs:** each PR is linked to its issue in GitHub's Development panel (chain PR to its sub-issue, feature PR to the feature issue). GitHub links a closing keyword only on a PR into the default branch, and the link outlives a retarget. So agentctl keeps `Closes #N` in the body, points the PR at `main` for a moment, then back at its own base. A base edit starts no CI. A merged PR can't be retargeted, so it can only be linked by hand.
- **Chain fields:** `publish-plan` gives each chain sub-issue the feature's Priority, plus a Size, Estimate, Start and Target date. The dates lay the chains back to back from the feature's Start date at `steps_per_day`, inside the feature's own window. Chains can share a day.
- **Step checklist:** the chain sub-issue's step checkboxes are ticked as each step's `done` commit lands.
- **`just gh-sync TOPIC=<t>`** re-applies all of this (links, sub-issues, blocked-by, milestones, cards, fields, checklists) to a feature already in flight. It also opens the issue of a chain planned after `publish-plan` (a human chain added late) and rewrites the feature PR's chain list. A chain whose PR is ready or merged has every step ticked. Safe to re-run; it changes nothing when GitHub already agrees.
- **`Draft` is added by hand**, once: the board's Status field ships without it. Every board-writing command checks the field's options before its first GitHub write and stops naming the missing ones.
- `gh` needs the `project` scope: `gh auth refresh -h github.com -s read:project,project`. Without `tool/agentctl/config.yaml` no board is written at all.
- **Milestone:** `feature-start` reads the feature issue's milestone and brief; `publish-plan` sets the milestone on the feature PR and the chain sub-issues; each chain preflight sets it on its chain PR. `feature-finish` closes the milestone once every issue in it is closed.
- **Blocked by:** a feature's `depends_on` in the milestone note becomes GitHub "blocked by" links, and `feature-start` refuses while a blocker is open (`FORCE=1` proceeds and records it in the requirements table). `publish-plan` marks each chain sub-issue blocked by the previous one.
- **Estimates:** `publish-plan` writes the plan's size to the board's Estimate and Target date; the wrap-up that moves the card to In review comments the drift report on the feature issue ([[workflow_reporting_and_docs#Estimates and the drift report]]).

## Rules

- `smriti-mono/.gitignore` ignores `*-wk-*/`.
- **Only the orchestrator runs git and `gh`.** Agents have no git write access, no `gh` and no network access to GitHub.
- **Closing keywords don't fire here.** `Closes #x` only auto-closes on merge into the default branch (`main`), and our PRs target `feat-*` and `dev`. The orchestrator closes issues itself.
- **You can't approve your own PR**, and every PR is opened as you. So acceptance is the merge itself, not a review approval.
- Review findings are posted as a `COMMENT` review with inline comments on the exact lines.
- **Labels:** `agent:running`, `agent:halted`, `agent:ready`, `spec-defect`, `amended`, and on a chain PR `agent:overridden` and `agent:deferred` (the review left findings for you, see [[workflow_review#Deferral]]).
- **A flaky network never duplicates.** A retried `gh pr create` or `gh issue create` first looks the PR (by head branch) or issue (by title) up; every comment and review ends in a hidden `<!-- agentctl:… -->` marker that a retry looks for before posting again.
- CI runs only on PRs into `main` because of GitHub plan limits. Green is proven locally by the gates. Extending CI to `dev` waits for a paid plan.

### Chain label lifecycle

```mermaid
stateDiagram-v2
    direction LR
    [*] --> running: preflight opens the draft PR
    running --> halted: rungs exhausted, dispute past the limit, budget or check failed
    halted --> running: you fix it (Agent-Phase: human) and rerun
    running --> ready: wrap-up marks the PR ready
    ready --> [*]: you merge (acceptance)
```

States are the labels `agent:running`, `agent:halted` and `agent:ready`. `agent:deferred` rides beside any of them while the PR's "Deferred findings" table is not empty.

## Issue and PR bodies

Every body is rendered from a template in `tool/agentctl/templates/`. Structure and facts come from the script. Haiku writes only the narrative placeholders (the "what changed and why" paragraph), from data the script passes in.

- **Feature PR:** `Closes #<n>`, references (`requirements.md`, `plan.md` links on `feat-<topic>`), then the chain checklist with each chain's PR link and state. Ticked by the orchestrator.
- **Chain sub-issue:** links to the chain directory and each step file (a checklist, ticked as steps finish) and the acceptance examples it covers.
- **Chain PR:**
  - `Closes #<sub-issue>`, the feature issue, and what it sits on: the chain PR below while that chain is unmerged, and the feature PR
  - steps checklist, ticked as step commits land
  - gate results
  - goldens the chain rendered, linked; you review them in **Files changed**
  - benchmark table against the baselines (report-only)
  - review outcome: confirmed and refuted findings
  - Deferred findings: what the review left for you ([[workflow_review#Deferral]])
  - arbiter rulings
  - Overrides: the human overrides the run honoured ([[workflow_resumability]])
  - cost table
  - lessons added

The template list is in [[workflow_reporting_and_docs#Templates]].
