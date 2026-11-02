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
- **per chain:** total tokens, list-price cost (notional on the Max plan), and over every run of the chain the active time, the time halted between runs and the time slept on usage limits ([[workflow_decisions#W73: The run record is complete enough to tune from|W73]])
- **per row:** tokens as in / out / cache

```mermaid
flowchart LR
    call["claude -p call<br/>usage + total_cost_usd"] --> ledger[("ledger JSONL")]
    gate["gate run"] --> ledger
    ledger --> tpl["cost-report.md template"]
    tpl --> pr["chain PR body<br/>per step · per role · per chain"]
    ledger --> notes["run notes at wrap-up,<br/>or at a halt (state dir)<br/>costs.base · failures.base"]
    ledger --> budget{"chain budget<br/>10× median,<br/>before each launch"}
    budget -- exceeded --> halt(["halt"])
```

### Run notes

The wrap-up commits the ledger's story into the vault, beside the plan, so cost and failures can be compared across features in Obsidian:

- `specs/<topic>/runs/chain-NN.md` (`tags: [chain-run]`): the frontmatter holds `cost_usd` (dollars), `tokens_m` (millions of tokens), `tokens` and its split `tokens_input`, `tokens_output`, `tokens_cache_read`, `tokens_cache_write`, `agent_runs` (agent records), `opus_cost_usd`, `review_cost_usd`, `gate_failures`, `halts`, `max_rung` (the highest rung a unit **passed** at), `runs`, `active_minutes`, `halted_minutes`, `slept_minutes`, `gate_minutes`, `deferred_findings` and `overrides`. The body is the PR's cost table, then **Launches** (one row per agent record: key, role, model and effort, rung, attempt, subtype, turns, tokens, peak context, minutes), **Gates** (per gate: runs, failures, minutes, longest run, packages run and cached), **Review** (raised, refuted, fixed, deferred per stage), **Disputes** (the arbiter's ruling per step) and the failures. [[costs.base]] sums them per feature.
- `specs/<topic>/runs/chain-NN/<where>-<gate>.md` and `halt-<where>.md` (`tags: [run-failure]`): one note per gate that failed at a step or the chain, however many times (`failures`), with the first failure's summary as `cause` and a different last one as `last_cause`; and one per halt, with its reason (`halt-<n>.md` when the halt named no unit). [[failures.base]] lists them.

Every figure comes from the ledger by the pure functions in `run_notes.dart` and `run_stats.dart`: `run_start` and `run_end` records bracket each run, so **active** time is the sum of the spans minus usage-limit sleeps and **halted** time the gaps between them (a run that was killed ends at its last record); `gate` records carry their seconds, `ruling` records the arbiter's verdicts. Time is never rebuilt from commit timestamps.

The ledger keeps every run of the chain, so halts from earlier runs are in the notes too. The `cause` is the gate's summary, a symptom; why an agent kept failing it is still read from the logs.

**A chain that never wraps up.** A halt cannot commit docs mid-step, so `reportHalt` writes the same note to `<state>/<topic>/runs/chain-NN.md` and posts the Launches and Gates tables in a collapsed `<details>` block of the halt comment. `feature-finish` copies the note and ledger of any chain the docs lack (`runs/chain-NN.md`, `runs/assets/chain-NN.jsonl`) into `docs/specs/<topic>/runs/` of the main checkout, uncommitted, before it deletes the state dir. A note that cannot be written is logged; the run goes on.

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
| `halt-report.md`, `halt-report-infra.md` (PR comment) | script |
| `spec-defect-issue.md` | script, plus the arbiter's ruling |
| `spec-amendment-issue.md` | script, plus the plan-amender's amendment |
| `review-finding.md` (inline comment) | script, from the finding and the skeptic's verdict |
| `cost-report.md` | script |
| `lesson.md` (one entry) | Haiku |
| `docs/_templates/spec_requirements.md` | `just spec` (also an Obsidian template) |

## Lessons log

Split by audience. The files are `docs/lessons/<role>.md` (planner, test-writer, implementer, reviewer). Each role reads **only its own** file, and a brief carries only some of it.

```mermaid
flowchart LR
    src["chain outcomes<br/>disputes · arbiter rulings ·<br/>phases at rung ≥ 3 · confirmed findings"] --> haiku["Haiku scribe<br/>tag · what went wrong · the rule · PR link"]
    haiku --> cap{"file at ~24 entries?"}
    cap -- yes --> merge["Haiku merges duplicates first"] --> file
    cap -- no --> file["docs/lessons/role.md"]
    file --> commit["committed on the chain branch<br/>reaches dev"]
    file --> brief["brief: newest lessons_max<br/>whose tag the role needs"]
```

- **Source:** at wrap-up, Haiku turns the chain's disputes, arbiter rulings, phases that needed rung ≥ 3, and confirmed review findings into entries: a tag, what went wrong, the rule that prevents it, and a link to the chain PR.
- **Format:** `- **2026-10-04** · [harness] <what> **Rule:** <rule> (<link>)`. Tags: `harness`, `assertions`, `layout`, `scope`, `docs`, `async`, `general`; a line with no tag reads as `general`. Plain text: `agentctl` parses it.
- **In a brief** ([[workflow_decisions#W67: A harness kit in the test-writer brief; scoped, capped lessons|W67]]): `lessonsFor` takes the newest `budgets.lessons_max` (default 8) entries whose tag the brief needs, plus `general`. The tags are decided in code (`lessonTags`): a test-writer brief for a `strict` step gets `assertions` and `async`, for a `behaviour` step also `harness`; the implementer, lint-fixer and fixer get `layout`, `scope`, `docs`; the reviewers, skeptic and arbiter get `assertions`, `scope`, `docs`.
- **Facts are not lessons:** what the Flutter test harness does is written once, in `docs/guides/testing.md` under "Harness pitfalls", which every test-writer brief inlines (`strict` and `behaviour` steps). A lesson recorded a third time becomes a `forbid_global` pattern or a lint.
- **Cap** ([[workflow_decisions#W32: Lessons files capped at about 40 entries|W32]], now 24): about 24 entries per file. Past that, a Haiku pass merges duplicates before new entries are added.
- The files are committed on the chain branch, so they reach `dev`.

## Plan format changes (for `/plan-feature`)

- `plan.md` declares `format: 2` in its frontmatter; `plan-check` rejects any other plan ([[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]]).
- Step frontmatter gains `forbid:`: regexes that must not appear in the step's diff. These make the **Don't** list machine-checkable for the deterministic check phase.
- IDs stay `CC-SS`.
- Step frontmatter gains `exemplar:`: one existing `*_test.dart` of at most 200 lines, inlined into the test-writer's brief ([[workflow_decisions#W67: A harness kit in the test-writer brief; scoped, capped lessons|W67]]).
- `agentctl plan-check` validates every step's size ([[planning#Step size]]), that every `forbid:` pattern and every `forbid_global:` pattern of `config.yaml` compiles, and that an `exemplar:` exists, is a test file and is short. A step with a commit on HEAD has already run, so its size and exemplar length are not re-measured.
- `/plan-feature` runs inside the feature worktree. It only writes markdown. `publish-plan` performs all GitHub side effects.
