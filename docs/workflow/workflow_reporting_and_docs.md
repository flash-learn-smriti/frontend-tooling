---
title: Cost, templates, lessons and plan format
aliases:
  - cost reporting
  - lessons log
  - templates
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[planning]]"
  - "[[documentation]]"
  - "[[W32]]"
---
# Cost, templates, lessons and plan format

What the [[agentic_workflow]] reports, the documents it generates, and what `/plan-feature` must write so the orchestrator can run it.

## Cost reporting

Every `claude -p --output-format json` call reports its own token usage and cost. The ledger stores them per invocation. The chain PR shows:

- **per step:** tokens and cost broken down by role and phase, the rung that passed, attempts
- **per role:** totals across the chain
- **per chain:** total tokens, list-price cost (notional on the Max plan), wall-clock time, time slept on usage limits

```mermaid
flowchart LR
    call["claude -p call<br/>usage + total_cost_usd"] --> ledger[("ledger JSONL")]
    gate["gate run"] --> ledger
    ledger --> tpl["cost-report.md template"]
    tpl --> pr["chain PR body<br/>per step · per role · per chain"]
    ledger --> budget{"chain budget<br/>2× median"}
    budget -- exceeded --> halt(["halt"])
```

## Templates

Templates live in `tool/agentctl/templates/`, except the spec template.

| Template | Filled by |
| --- | --- |
| `feature-pr.md` | script |
| `chain-issue.md` | script |
| `chain-pr.md` | script, plus Haiku narrative |
| `commit.md` (message + trailers) | script, from the step file's `commit:` |
| `halt-report.md` (PR comment) | script |
| `spec-defect-issue.md` | script, plus the arbiter's ruling |
| `review-finding.md` (inline comment) | script, from the finding and the skeptic's verdict |
| `cost-report.md` | script |
| `lesson.md` (one entry) | Haiku |
| `docs/_templates/spec_requirements.md` | `just spec` (also an Obsidian template) |

## Lessons log

Split by audience. The files are `docs/lessons/<role>.md` (planner, test-writer, implementer, reviewer). Each role reads **only its own** file, through the SessionStart hook.

```mermaid
flowchart LR
    src["chain outcomes<br/>disputes · arbiter rulings ·<br/>phases at rung ≥ 3 · confirmed findings"] --> haiku["Haiku scribe<br/>what went wrong · the rule · PR link"]
    haiku --> cap{"file at ~40 entries?"}
    cap -- yes --> merge["Haiku merges duplicates first"] --> file
    cap -- no --> file["docs/lessons/role.md"]
    file --> commit["committed on the chain branch<br/>reaches dev"]
    file --> hook["SessionStart hook<br/>each role reads only its file"]
```

- **Source:** at wrap-up, Haiku turns the chain's disputes, arbiter rulings, phases that needed rung ≥ 3, and confirmed review findings into entries: what went wrong, the rule that prevents it, and a link to the chain PR.
- **Cap** ([[W32]]): about 40 entries per file. Past that, a Haiku pass merges duplicates before new entries are added.
- The files are committed on the chain branch, so they reach `dev`.

## Plan format changes (for `/plan-feature`)

- `plan.md` gains a **Goals** table: `| Goal | Chain | Steps | What is green at the end |`.
- Step frontmatter gains:
  - `goal: G1`
  - `forbid:` regexes that must not appear in the step's diff. These make the **Don't** list machine-checkable for the deterministic check phase.
- IDs stay `CC-SS`. The goal lives in frontmatter and trailers, not in the directory tree.
- `agentctl plan-check` validates:
  - every step has a goal
  - goals are contiguous within a chain
  - a chain's last step closes its last goal
  - every `forbid:` pattern compiles
- `/plan-feature` runs inside the feature worktree. It only writes markdown. `publish-plan` performs all GitHub side effects.
