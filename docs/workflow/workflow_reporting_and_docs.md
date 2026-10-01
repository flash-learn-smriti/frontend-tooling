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
  - "[[workflow_decisions#W32: Lessons files capped at about 40 entries|W32]]"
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
    ledger --> notes["run notes at wrap-up<br/>costs.base · failures.base"]
    ledger --> budget{"chain budget<br/>10× median,<br/>before each launch"}
    budget -- exceeded --> halt(["halt"])
```

### Run notes

The wrap-up commits the ledger's story into the vault, beside the plan, so cost and failures can be compared across features in Obsidian:

- `specs/<topic>/runs/chain-NN.md` (`tags: [chain-run]`): the frontmatter holds `cost_usd` (dollars), `tokens_m` (millions of tokens), `agent_runs`, `opus_cost_usd`, `review_cost_usd`, `gate_failures`, `halts` and `max_rung`; the body is the PR's cost table and a table of the failures. [[costs.base]] sums them per feature.
- `specs/<topic>/runs/chain-NN/<where>-<gate>.md` and `halt-<where>.md` (`tags: [run-failure]`): one note per gate that failed at a step, goal or the chain, however many times (`failures`), with the first failure's summary as `cause` and a different last one as `last_cause`; and one per halt, with its reason. [[failures.base]] lists them.

The ledger keeps every run of the chain, so halts from earlier runs are in the notes too. A chain that never reaches wrap-up gets no notes. The `cause` is the gate's summary, a symptom; why an agent kept failing it is still read from the logs.

## Estimates and the drift report

Estimates are calendar days, never working days. The numbers live in each spec's `requirements.md` frontmatter, so there is no shared log to conflict; `docs/bases/estimates.base` lists them.

| Key | Written by | Meaning |
| --- | --- | --- |
| `estimate_steps`, `estimate_days` | `feature-start`, from the milestone estimate on the issue | what the milestone planner expected |
| `planned_steps`, `planned_days` | `publish-plan` | agent steps only (a human chain has no measured actuals) and ⌈steps ÷ steps per day⌉ |
| `actual_days`, `steps_per_day_actual` | the wrap-up that moves the card to In review | hours ÷ 24 from the feature's earliest `Agent-Phase: start` commit to now, and `planned_steps` ÷ `actual_days`, each to 0.1 |

A feature with no start commit (a chain run by hand) gets no actuals and does not count.

The same wrap-up **comments on the feature issue**: a table of estimate, plan and actual steps and days, then `Speed: N days ahead of plan` (or `behind`) and, when the milestone gave an estimate, `Scope: +N steps vs. the milestone estimate`. The estimate row and the scope line are left out without one.

`just estimates` prints the median `steps_per_day_actual` of the finished features. Once three are finished it recommends the median over `steps_per_day` in `tool/agentctl/config.yaml`; you change the config, it never does. `/plan-milestone` runs it first.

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
- **Cap** ([[workflow_decisions#W32: Lessons files capped at about 40 entries|W32]]): about 40 entries per file. Past that, a Haiku pass merges duplicates before new entries are added.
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
