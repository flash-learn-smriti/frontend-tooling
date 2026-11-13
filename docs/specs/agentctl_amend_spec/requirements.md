---
tags:
  - spec
topic: agentctl_amend_spec
status: In progress
created: 2026-11-01
issue: "[#266](https://github.com/Shakleen/smriti-frontend/issues/266)"
estimate_steps: 47
estimate_days: 5
self_hosting: true
planned_steps: 44
planned_days: 5
---
# Agentctl amend spec

|                    |                                                                                                             |
| ------------------ | ----------------------------------------------------------------------------------------------------------- |
| **Status**         | In progress |
| **Created**        | 2026-11-01                                                                                                  |
| **Last updated**   | 2026-11-02 |
| **Owner**          | Shakleen Ishfar                                                                                             |
| **App version**    | 0.5.11+1                                                                                                    |
| **Target version** | _TBD_                                                                                                       |
| **GitHub issue**   | [#266](https://github.com/Shakleen/smriti-frontend/issues/266)                                              |
| **Milestone**      | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch**         | `feat-agentctl_amend_spec`                                                                                  |
| **PR**             | _none yet_                                                                                                  |
| **Plan**           | `plan.md` in this folder — written by `/plan-feature agentctl_amend_spec`                                   |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_amend_spec` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Check scope | Done | 3 | — |
| 02 | Gate fixes | Done | 8 | — |
| 03 | Review split | Done | 3 | — |
| 04 | Amend rules | Done | 8 | — |
| 05 | Amender | Done | 6 | — |
| 06 | Green wiring | Done | 9 | — |
| 07 | Gate disputes | Ready for review | 7 | 2026-11-02 |
| 08 | Human docs | Pending | 3 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Today, when the arbiter rules a test dispute `spec_wrong`, the chain opens a spec-defect issue
and halts for a human. Instead, a new `plan-amender` role (Opus, medium effort, prompt under
`tool/agentctl/prompts/`) gets the dispute, the ruling, the step file and its linked notes, and
returns a minimal edit to the disputed step file, and only if needed to later steps of the same
chain. Agents still cannot write `docs/`: the orchestrator applies the edit, re-runs
`plan-check`, and commits it with an `Agent-Phase: amend` trailer. The spec-defect issue is still
opened, labelled `amended` and linking the commit, so a human reviews the change in the PR.

October's halt record shows `spec_wrong` is rare (2 of 66 rulings) while the red and check gates
halt often on a plan that forgot something: a `files:` list missing a file the **Do** list forces
to change, or cases an earlier step already made pass. So the red and check ladders are
arbitrated too, and the amendment may add `files:` entries (within the three-file cap) and
`passes_at_red:` cases, besides `tests:` cases and `deps:`. After a green amendment a `red-fix`
corrects the tests and green resumes with the ruling; after a red or check amendment the gate runs
again. Limits, each halting exactly as today: one amendment per step; an edit that touches
`requirements.md`, a note, `stubs:`, `packages:` or another key; a list that loses an entry; a
failed `plan-check`; or more than 40 changed lines.

The gates the amendment relies on are fixed first: the check gate judges the step's net change
and leaves a bloc `barrel.dart` beside a listed file and a listed part's library imports alone; a
human fix commit restarts the phase budget, and the halt names the budget that ran out; an
`// ignore:` inside a string is no ignore comment; the chain gate leaves out failures already red
at the chain base, and wrap-up keeps lessons files within their cap; and an overrun quality
review batch is reviewed again in halves. Leaves out a proactive challenge of plans that are not
blocked.

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. A `spec_wrong` ruling in a step with no amendment yet launches the
   [[specs/agentctl_amend_spec/notes/plan_amender|plan-amender]] (Opus, medium, read-only), and nothing else does (A1, A14).
2. The amender returns an [[specs/agentctl_amend_spec/notes/amendment|Amendment]], the whole new content of each step file
   it changes, or declines (A12).
3. The orchestrator applies an amendment only within the
   [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]] (A6–A10), and only when
   [[specs/agentctl_amend_spec/notes/plan_checker|plan-check]] still passes (A11), in the
   [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] (A2).
4. Deps the amendment adds to the disputed step are applied and committed before the amendment
   (A15).
5. An applied amendment opens the spec-defect issue labelled `amended`, which links the commit
   ([[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]], A3). After a green dispute the step continues as after
   `test_wrong`: red-fix, then green with the ruling and the amendment (A4).
6. Every refusal, including a second `spec_wrong` in the same step, halts exactly as today and
   names its reason (A5, A13).
7. An interrupted run resumes with the red-fix pending and the ruling intact (A16, A17), and an
   amendment reaches every later phase and step (A18).
8. The role and its prompts are pinned (A19).
9. A `test_dispute` at the red or the check gate is arbitrated from the gate's own result
   ([[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]], A29); `spec_wrong` amends the step and the gate runs
   again (A30), any other ruling sends the ladder on with it (A31), and a resume re-runs the gate
   (A32).
10. The check gate judges the step's net change (A20) and holds neither a `barrel.dart` beside a
    listed file (A21) nor an import-only edit of a listed part's library (A22) to `files:`.
11. A human fix commit restarts its step's phase budget (A23), and a budget halt names the budget
    that ran out (A24).
12. An `// ignore:` inside a string literal is not a new ignore comment (A25).
13. The chain gate does not fail on tests already failing at the chain base (A26), and wrap-up
    keeps every lessons file within its cap (A27).
14. A quality review batch whose reviewer overruns is reviewed once more in two halves (A28).

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about, one behaviour note each (template
     `spec_behaviour`), listed here as one link per note. The planner derives the rest with you,
     and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_amend_spec/notes/a1_amender_launch|A1 — the amender is launched]]
- [[specs/agentctl_amend_spec/notes/a2_amend_commit|A2 — a valid amendment is committed]]
- [[specs/agentctl_amend_spec/notes/a3_amended_issue|A3 — the amended issue]]
- [[specs/agentctl_amend_spec/notes/a4_red_fix_then_green|A4 — red-fix, then green with the amendment]]
- [[specs/agentctl_amend_spec/notes/a5_one_per_step|A5 — one amendment per step]]
- [[specs/agentctl_amend_spec/notes/a6_path_refused|A6 — an edit outside the chain's steps is refused]]
- [[specs/agentctl_amend_spec/notes/a7_key_refused|A7 — a changed frontmatter key is refused]]
- [[specs/agentctl_amend_spec/notes/a8_tests_and_deps|A8 — what tests:, deps:, files: and passes_at_red: may become]]
- [[specs/agentctl_amend_spec/notes/a9_body_refused|A9 — a changed outline is refused]]
- [[specs/agentctl_amend_spec/notes/a10_line_limit|A10 — 40 changed lines pass, 41 halt]]
- [[specs/agentctl_amend_spec/notes/a11_plan_check_fails|A11 — a failed plan-check restores the files]]
- [[specs/agentctl_amend_spec/notes/a12_cannot_amend|A12 — the amender declines or answers badly]]
- [[specs/agentctl_amend_spec/notes/a13_refusal_halts|A13 — a refusal halts as today]]
- [[specs/agentctl_amend_spec/notes/a14_other_rulings|A14 — other rulings never amend]]
- [[specs/agentctl_amend_spec/notes/a15_amended_deps|A15 — amended deps are applied before the amend commit]]
- [[specs/agentctl_amend_spec/notes/a16_resume_red_fix|A16 — a resume after the amend commit runs the red-fix first]]
- [[specs/agentctl_amend_spec/notes/a17_resume_ruling|A17 — a resumed green keeps the ruling]]
- [[specs/agentctl_amend_spec/notes/a18_fresh_step|A18 — an amendment reaches every later phase and step]]
- [[specs/agentctl_amend_spec/notes/a19_role_and_prompts|A19 — the role and its prompts]]
- [[specs/agentctl_amend_spec/notes/a20_net_change|A20 — the check gate judges the net change]]
- [[specs/agentctl_amend_spec/notes/a21_bloc_barrel|A21 — a barrel beside a listed file]]
- [[specs/agentctl_amend_spec/notes/a22_part_library|A22 — the library of a listed part]]
- [[specs/agentctl_amend_spec/notes/a23_budget_reset|A23 — a human commit resets the phase budget]]
- [[specs/agentctl_amend_spec/notes/a24_phase_capped_kill|A24 — the halt names the budget that stopped the run]]
- [[specs/agentctl_amend_spec/notes/a25_ignore_in_string|A25 — an ignore inside a string]]
- [[specs/agentctl_amend_spec/notes/a26_predating_failures|A26 — failures that predate the chain]]
- [[specs/agentctl_amend_spec/notes/a27_lessons_cap|A27 — a lessons file stays within its cap]]
- [[specs/agentctl_amend_spec/notes/a28_review_split|A28 — an overrun review batch is reviewed in halves]]
- [[specs/agentctl_amend_spec/notes/a29_gate_dispute|A29 — a gate dispute is arbitrated]]
- [[specs/agentctl_amend_spec/notes/a30_gate_amend|A30 — a spec_wrong gate ruling amends the step and re-runs the gate]]
- [[specs/agentctl_amend_spec/notes/a31_gate_ruling|A31 — any other gate ruling continues the ladder]]
- [[specs/agentctl_amend_spec/notes/a32_gate_resume|A32 — a resume after a gate amendment]]

## States

- **First dispute in a step**: amended, or halted with the reason.
- **Second `spec_wrong` in an amended step**: halts as today (A5).
- **`disputes_per_step` spent**: halts before the arbiter, as today; test and gate disputes count
  together, and an amendment counts as one dispute.
- **Interrupted** between the amend commit and the red-fix of a green dispute: the red-fix runs
  first on resume (A16). After a red or check amend commit, that phase's gate runs first (A32).
  Between the deps commit and the amend commit, the dirty tree halts preflight for a human, as any
  dirty tree does.
- **Interrupted** between the amend commit and the amended issue: the resume goes on, but the
  issue is not opened. The amend commit is still in the chain PR's diff.
- **No feature issue**: the amended issue is not linked as a sub-issue, as today.
- **No `disputes.json` entry** on resume (another machine): the red-fix gets a text built from the
  amend commit (A16), and green gets no ruling.
- **No `AGENT_CACHE_DIR`** for the chain gate: nothing runs at the chain base, and every failure
  counts as today (A26).
- **A human commit with no time** (a commit list from before this feature): the phase budget is
  not reset (A23).

## Breakpoints

Not applicable: a CLI change with no UI.

## Deletions and replaced behaviour

- The unconditional halt on `spec_wrong` becomes the fallback for a refused amendment.
- `GreenPhase.openSpecDefect` moves to `SpecIssues.openSpecDefect`.
- `prompts/arbiter.md` loses "The run halts and a human fixes the spec".
- "Two agents in a row dispute the gate" no longer halts the red and check ladders: their
  disputes are arbitrated.
- `StepContext.agentChanges` no longer unions every commit's changes.
- `capLessons` no longer keeps a document still over the cap.
- The docs' "spec wrong → halt" lines and their budget lines (chain 08, D15).

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- At most one plan-amender launch per step, and one plan-check per amendment (A1, A2).
- The chain gate runs nothing at the chain base unless a test fails, and then only the failing
  files (A26).
- Hand-written `lib/` files stay at or under 400 lines.

## Out of scope

<!-- What this change explicitly does not do. -->

- A proactive challenge of plans that are not blocked.
- Amending a finished step, a note, `requirements.md` or `plan.md`.
- Disputes of the polish ladder (lint-fixer) and of the chain-gate and review fixers.
- A new section in the chain PR body: the amend commit is in the PR diff and the issue links it.
- Resuming an interrupted red-fix agent session, and seeding a red or check ruling on resume.
- Making the role's model, effort or the 40-line cap configurable.
- Splitting a spec review or a review half that overruns, and a diagnostician or skeptic that
  does; one agent retry for a characterize red or a snap render failure; halting an infra failure
  after one run; new plan-check rules; polish reverting a human commit's hunks.

## Wireframes

<!-- Put images in this spec's assets/ folder and embed them: ![[specs/agentctl_amend_spec/assets/mobile.png]].
     Sketch with Excalidraw ("Create new drawing and embed into active document"); it lands in
     assets/ with an SVG export beside it. Flows and state machines: a mermaid block instead. -->

## Open questions

<!-- Anything you already know is undecided. The planner will grill you on the rest. -->

None left after planning.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
