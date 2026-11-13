---
tags:
  - spec
topic: agentctl_workflow_doc
status: Planned
created: 2026-11-09
issue: "[#269](https://github.com/flash-learn-smriti/smriti-frontend/issues/269)"
estimate_steps: 15
estimate_days: 2
planned_steps: 0
planned_days: 1
---
# Agentctl workflow doc

| | |
| --- | --- |
| **Status** | Planned |
| **Created** | 2026-11-09 |
| **Last updated** | 2026-11-09 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.6.0+3 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#269](https://github.com/flash-learn-smriti/smriti-frontend/issues/269) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_workflow_doc` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_workflow_doc` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_workflow_doc` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
_Not planned yet._
<!-- progress:end -->

## Overview

Rewrites `docs/workflow/*` and `docs/guides/planning.md` to describe the orchestrator as it now
is. Each concept gets one [[specs/agentctl_workflow_doc/notes/concept_note|concept note]]: gates,
phases, tdd modes, roles, the ladder, disputes, amendment, review, declared dependencies,
protected paths, self hosting and the code architecture. Each fact is stated once and linked from
everywhere else. The claims the code no longer bears out are removed, and
`tool/agentctl/AGENTS.md` points into the notes. `just docs-check` stays clean.

The milestone brief named four outdated passages. An audit against the code found only one of
them in the docs ("agents can never write `tool/`"), and about forty others. The audited list
replaces the named one. Everything is a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]],
since `docs/` stays protected under self hosting. The app's own guides are left out.

## Functional requirements

1. Each workflow concept has one concept note in `docs/workflow/`, with its members under their
   own headings, an **In the code** list of symbols and a **Why** list of decision links; A2.
2. A concept's facts appear only in its note. Every other doc links it, and `planning.md` keeps
   only what a plan says; A3, A5.
3. No doc claims what the code no longer does: wrong paths, roles, phases, limits, halts or
   protected paths; A4.
4. The existing notes keep their names, and `planning.md` its headings, so every inbound link
   still resolves; A1, A5.
5. The decision log marks outdated decisions superseded without rewriting them; A7.
6. `tool/agentctl/AGENTS.md` names every concept note by path; A6.
7. The stale text the audit found outside `docs/` (the plan-feature skill, the feature-PR
   template, three comments) is corrected; A8.

## Acceptance examples

- [[specs/agentctl_workflow_doc/notes/a1_docs_check_clean|A1 — The vault stays clean after every step]]
- [[specs/agentctl_workflow_doc/notes/a2_one_note_per_concept|A2 — One note per concept]]
- [[specs/agentctl_workflow_doc/notes/a3_fact_stated_once|A3 — A fact is stated once]]
- [[specs/agentctl_workflow_doc/notes/a4_stale_phrases|A4 — No stale claim survives]]
- [[specs/agentctl_workflow_doc/notes/a5_planning_headings|A5 — planning.md keeps its anchors and links the notes]]
- [[specs/agentctl_workflow_doc/notes/a6_agents_md_points_in|A6 — tool/agentctl/AGENTS.md points into the notes]]
- [[specs/agentctl_workflow_doc/notes/a7_superseded_marks|A7 — Outdated decisions are marked, not rewritten]]
- [[specs/agentctl_workflow_doc/notes/a8_outside_docs|A8 — Stale text outside docs/ is gone]]

## States

Not a UI change. The one state that matters is between commits: after every step the vault is
link-clean (A1), and a concept note may still be unlinked from notes a later step rewrites.

## Breakpoints

None: documentation only.

## Deletions and replaced behaviour

- `agentic_workflow`'s *Implementation* table: replaced by `workflow_architecture`.
- `workflow_reporting_and_docs`'s *Plan format changes* section: history, deleted.
- `workflow_sandbox_findings`'s *Verified agent sandbox baseline* (replaced by a pointer to
  `agentctl sandbox-settings <role>`) and *Verify before building* (done).
- The *Escalation ladder* section of `workflow_roles_and_models`: moved to `workflow_ladder`.
- Every restated rule in `planning.md`, `workflow_chain_run`, `workflow_terminology`,
  `workflow_enforcement`, `workflow_resumability` and `feature_runbook`: replaced by a link.
- `planning.md`'s links to four spec notes, which stay as history: replaced by links to the
  concept notes.
- No file is renamed or deleted.

## Non-functional requirements

- `just docs-check` clean after every step.
- No note names a config value, a test count or a duration ([[specs/agentctl_workflow_doc/notes/d8_config_keys|D8]]).

## Out of scope

- The app's guides in `docs/guides/`, other than `planning.md`, the one contradicted bullet of
  `testing.md` and its self-hosting link.
- Rewriting the bodies of `workflow_decisions` or the findings in `workflow_sandbox_findings`.
- The finished specs and their notes.
- Changing agentctl behaviour, including the code oddities the audit found (plan **Follow-ups**),
  and the agent-facing "frozen test or `tool/`" text in `prompts/fixer.md` and `brief_fragments.dart`.
- The lessons files.

## Wireframes

None.

## Open questions

None open. If `agentctl_finish` chain 02 (still pending) lands `tool/agentctl` 0.93.1 first, this
plan's Versions move up one patch before 01-01 runs.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
