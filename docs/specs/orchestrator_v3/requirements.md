---
tags:
  - spec
topic: orchestrator_v3
status: In progress
created: 2026-09-30
issue: "[#181](https://github.com/Shakleen/smriti-frontend/issues/181)"
planned_steps: 9
planned_days: 1
actual_days: 0.2
steps_per_day_actual: 45.0
---
# Orchestrator v3

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-09-30 |
| **Last updated** | 2026-09-30 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.4.44+0 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#181](https://github.com/Shakleen/smriti-frontend/issues/181) |
| **Branch** | `feat-orchestrator_v3` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature orchestrator_v3` |

## Progress

<!-- Maintained by `just progress TOPIC=orchestrator_v3` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Planner and briefs | Done | 8 | — |
| 02 | Stacked chains | Done | 6 | — |
| 03 | Milestones | Done | 7 | — |
| 04 | Board lifecycle | Done | 7 | — |
| 05 | Fuzz pure | Done | 5 | — |
| 06 | Fuzz data | Ready for review | 4 | 2026-09-30 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->
Improve agentic workflow beyond simple feature implementation.

The workflow today plans and runs one feature at a time, one chain per `just chain` run, and
waits for each chain PR to merge before the next starts. Specs barely use the Obsidian vault's
linking, so the same entity is re-described in every step file. Nothing plans above a single
feature, and nothing measures how long features really take. Tests are example-based only.

This change adds four things: linked spec notes that agents also receive, stacked chain PRs so
a whole feature runs unattended while you review, a milestone planner with the **Smriti**
GitHub project board and estimate tracking, and property-based tests for the domain and data
layers. Three of the four change the workflow's own protected files (`tool/`, `.claude/`,
`docs/`, `justfile`), so those chains are run by hand; the fuzzing chains run through
`agentctl` and are the first stacked run — see [[specs/orchestrator_v3/plan|plan]].

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. Currently, **Obsidian** is used to view docs. But the Opus planner does not leverage the obsidian style linking note mechanism to write the `requirement.md` (refined `requirement.md` after the user writes it), `plan.md`, and the work distributed markdown files for chains, goals, etc. The planner must be updated to better leverage obsidian style markdown linking. Items that are frequently mentioned across multiple files must be a separate note and linked.
   - A named thing backticked in the bodies of 3 or more of a spec's files gets a note in `docs/specs/<topic>/notes/`, linked path-qualified; `plan-check` enforces it.
   - Every note a step file links is inlined into that step's agent brief (depth 1); multi-line acceptance examples reach the brief whole.
   - A step can be marked `runner: human`; `run-chain` refuses such a chain.
2. **Fuzz Testing**: Adopt property based fuzzing to test domain and data layer.
   - `kiri_check` with a fixed seed and run count through a `test_support` wrapper; a first wave of properties across `flash_card`, `core`, `feature_deck`, `feature_card`, `feature_note` and `feature_auth`; the planner, test-writer and `testing.md` adopt it.
   - `parseSteps` / `formatSteps` move from `feature_deck` presentation into its domain layer, and the round trip is fixed.
   - Tests that pin existing behaviour run as `tdd: characterize`: they must pass at red, and a failing one halts for you.
3. **Long term planning**: Adopt support for GitHub projects and milestones. Create a separate long term planner which guides the projects long term goals. Basically this long term planner will take in more vague requirements and then help the project owner plan features. The workflow will broaden: 
       - Milestones encompass multiple related features and is more vague about implementation details. For example: app settings page.
       - Features are specific. For example: import/export mechanism in settings, color scheme editing mechanism in settings, profile section in settings, etc. Each of these get a `feat` branch merge into dev. Only the feature issues are tied to the milestone.
       - Features are planned through GitHub projects for teams to view. Agents can assign what is a draft (the feature planning started. user is writing requirements), ready (user finalized plan with claude opus), in progress (orchestrator working on feature), review (orchestrator done with feature chain awaiting review), and finally done (PR merged).
   - `/plan-milestone` writes `docs/milestones/<slug>.md`; `just publish-milestone` creates the milestone, feature issues, "blocked by" dependencies and board items with Priority, Size, Estimate and dates.
   - Dependencies between features are enforced by `feature-start`; chain order is mirrored as "blocked by" links between chain sub-issues.
   - Estimates (10 steps per day by default) are compared with actual run time per feature, reported on the issue and tracked in requirements frontmatter.
4. **Stacked diffs integration**: Currently, the orchestrator implements one chain and stops. This should be extended to let the orchestrator to continue implementing the entire feature and push PRs as stacked PRs. Human reviews the PRs while the orchestrator works.
   - `just feature-run` runs every unfinished chain; each chain branches from and targets the previous chain's branch; `just restack` carries merges and hand fixes upward with merge commits only.

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about. The planner derives the rest with
     you, and every step's tests trace back to one of these. Number them A1, A2, ... -->

### Linked notes and briefs

- [[specs/orchestrator_v3/notes/a1_given_deckoptionsmodel_appears_in_the_bodies|A1 — Given DeckOptionsModel appears in the bodies]]
- [[specs/orchestrator_v3/notes/a2_given_the_same_spec_where_one|A2 — Given the same spec where one]]
- [[specs/orchestrator_v3/notes/a3_given_an_identifier_in_the_bodies|A3 — Given an identifier in the bodies]]
- [[specs/orchestrator_v3/notes/a4_given_a_step_linking_note_x|A4 — Given a step linking note X]]
- [[specs/orchestrator_v3/notes/a5_given_note_x_links_note_z|A5 — Given note X links note Z]]
- [[specs/orchestrator_v3/notes/a6_given_acceptance_example_a2_spans_3|A6 — Given acceptance example A2 spans 3]]
- [[specs/orchestrator_v3/notes/a7_given_every_step_of_chain_02|A7 — Given every step of chain 02]]
- [[specs/orchestrator_v3/notes/a8_given_a_chain_mixing_runner_human|A8 — Given a chain mixing runner: human]]
- [[specs/orchestrator_v3/notes/a47_given_a_tdd_characterize_step_whose|A47 — Given a tdd: characterize step whose]]
- [[specs/orchestrator_v3/notes/a48_given_a_tdd_characterize_step_with|A48 — Given a tdd: characterize step with]]
- [[specs/orchestrator_v3/notes/a49_given_a_tdd_characterize_step_that|A49 — Given a tdd: characterize step that]]

### Stacked chains

- [[specs/orchestrator_v3/notes/a9_given_chain_01_s_pr_is|A9 — Given chain 01's PR is ready]]
- [[specs/orchestrator_v3/notes/a10_given_chain_01_s_pr_is|A10 — Given chain 01's PR is draft]]
- [[specs/orchestrator_v3/notes/a11_given_chain_01_merged_into_feat|A11 — Given chain 01 merged into feat-t]]
- [[specs/orchestrator_v3/notes/a12_given_chain_01_was_squash_merged|A12 — Given chain 01 was squash-merged]]
- [[specs/orchestrator_v3/notes/a13_given_chain_01_s_pr_was|A13 — Given chain 01's PR was closed]]
- [[specs/orchestrator_v3/notes/a14_given_an_agent_phase_human_fix|A14 — Given an Agent-Phase: human fix pushed]]
- [[specs/orchestrator_v3/notes/a15_given_chains_01_03_with_01|A15 — Given chains 01–03 with 01 ready]]
- [[specs/orchestrator_v3/notes/a16_given_every_chain_is_ready_or|A16 — Given every chain is ready or]]
- [[specs/orchestrator_v3/notes/a17_given_chain_02_s_pr_merged|A17 — Given chain 02's PR merged into]]

### Milestones, board and estimates

- [[specs/orchestrator_v3/notes/a18_given_a_milestone_note_with_3|A18 — Given a milestone note with 3]]
- [[specs/orchestrator_v3/notes/a19_given_nothing_changed|A19 — Given nothing changed]]
- [[specs/orchestrator_v3/notes/a20_given_a_feature_removed_from_the|A20 — Given a feature removed from the]]
- [[specs/orchestrator_v3/notes/a21_given_b_has_depends_on_a|A21 — Given B has depends_on: A]]
- [[specs/orchestrator_v3/notes/a22_given_a_dependency_cycle_a_b|A22 — Given a dependency cycle A→B→A in]]
- [[specs/orchestrator_v3/notes/a23_given_the_board_lacks_a_status|A23 — Given the board lacks a Status]]
- [[specs/orchestrator_v3/notes/a24_given_n_is_blocked_by_open|A24 — Given n is blocked by open]]
- [[specs/orchestrator_v3/notes/a25_given_n_has_milestone_m_and|A25 — Given n has milestone M and]]
- [[specs/orchestrator_v3/notes/a26_given_n_has_no_milestone|A26 — Given n has no milestone]]
- [[specs/orchestrator_v3/notes/a27_when_publish_plan_runs|A27 — When publish-plan runs]]
- [[specs/orchestrator_v3/notes/a28_when_a_chain_preflight_opens_its|A28 — When a chain preflight opens its]]
- [[specs/orchestrator_v3/notes/a29_given_another_chain_is_not_yet|A29 — Given another chain is not yet]]
- [[specs/orchestrator_v3/notes/a50_given_the_main_checkout_is_not|A50 — Given the main checkout is not]]
- [[specs/orchestrator_v3/notes/a30_when_feature_finish_runs|A30 — When feature-finish runs]]
- [[specs/orchestrator_v3/notes/a41_given_chains_01_03|A41 — Given chains 01–03]]
- [[specs/orchestrator_v3/notes/a42_given_a_feature_estimated_at_15|A42 — Given a feature estimated at 15–25]]
- [[specs/orchestrator_v3/notes/a43_given_a_3_days_then_b|A43 — Given A (3 days) then B]]
- [[specs/orchestrator_v3/notes/a44_given_a_plan_with_23_steps|A44 — Given a plan with 23 steps]]
- [[specs/orchestrator_v3/notes/a45_given_the_first_preflight_at_10|A45 — Given the first preflight at 10-01]]
- [[specs/orchestrator_v3/notes/a46_given_2_finished_features|A46 — Given 2 finished features]]

### Property-based tests

- [[specs/orchestrator_v3/notes/a31_given_fuzzproperty_with_no_config|A31 — Given fuzzProperty with no config]]
- [[specs/orchestrator_v3/notes/a32_given_any_list_of_1_10|A32 — Given any list of 1–10 positive]]
- [[specs/orchestrator_v3/notes/a33_given_any_value_of_each_flash|A33 — Given any value of each flash_card]]
- [[specs/orchestrator_v3/notes/a34_given_any_card_state_and_rating|A34 — Given any card state and rating]]
- [[specs/orchestrator_v3/notes/a35_given_any_inputs|A35 — Given any inputs]]
- [[specs/orchestrator_v3/notes/a36_given_any_string_s|A36 — Given any string s]]
- [[specs/orchestrator_v3/notes/a37_given_any_query_string|A37 — Given any query string]]
- [[specs/orchestrator_v3/notes/a38_given_any_valid_card_or_note|A38 — Given any valid card or note]]
- [[specs/orchestrator_v3/notes/a39_given_a_dao_returns_left_storageexception|A39 — Given a DAO returns Left(StorageException) of]]
- [[specs/orchestrator_v3/notes/a40_given_any_auth_dto|A40 — Given any auth DTO]]
- [[specs/orchestrator_v3/notes/a51_given_a|A51 — Given 'a. .']]

## States

<!-- Empty, loading, error, offline, first-run, one item, hundreds of items. -->

Tooling, no UI. The states that matter:

- **No milestone** on the feature issue: every milestone write is skipped (A26).
- **Issue not on the board**: added before its first status write (A30).
- **Board missing a Status option** (`Draft` must be added by hand once): fail before any write (A23).
- **Lower chain not ready / squash-merged / closed / merged out of order**: stop or halt (A10, A12, A13, A17).
- **Fewer than 3 finished features**: estimates keep the configured `steps_per_day` (A46).
- **`gh` token without the `project` scope**: board commands fail with the `gh auth refresh -h github.com -s read:project,project` hint.

## Breakpoints

<!-- What differs between mobile (< 600), tablet (< 1024) and desktop — and what doesn't. -->

None — no UI changes.

## Deletions and replaced behaviour

<!-- Existing widgets, routes, strings, tables or shortcuts this removes or changes. -->

- Preflight's "previous chain PR must be merged" rule becomes "ready or merged" (stacking).
- Chain PRs are merged with a **merge commit**, no longer squashed; the docs' branch-flow diagram changes with it.
- `parseSteps` / `formatSteps` leave `feature_deck/lib/src/presentation/bloc/deck_options_bloc/inputs.dart` and their tests leave `test/presentation/…/inputs_test.dart`.
- `_formatStep`'s whole-seconds fallback (`"0s"` for 500 ms) is replaced by decimal seconds.
- Brief acceptance lines stop truncating at the first line.
- The "Milestones / Projects boards" row of `workflow_not_included` is removed; "Parallel chains or features" stays.

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain) — enforced by the goal gates on the agent chains; the hand-run `tool/agentctl` chains aim for it with `dart test --coverage` but no gate enforces it.
- Deterministic: every property uses a fixed seed; every board, milestone and dependency write is idempotent.
- Restack never rewrites history: merges and fast-forward pushes only.
- `just agentctl-test` green at the end of every hand-run chain.

## Out of scope

<!-- What this change explicitly does not do. -->
1. UI fuzz testing
2. Platform channel fuzz testing
3. Flutter engine fuzz testing
4. Agents acting on PR review comments.
5. Parallel chains or parallel features; stacking one feature on another's unfinished branch.
6. Automatic milestone closing; deleting or closing issues dropped from a milestone note.
7. Rewriting existing specs (`improve_identification`) to the linked-notes format.
8. Adding the board's `Draft` Status option from code (done once by hand).
9. Letting agents edit `tool/`, `.claude/`, `docs/` or `justfile`.

## Wireframes

<!-- Put images in this spec's assets/ folder and embed them: ![[specs/orchestrator_v3/assets/mobile.png]].
     Sketch with Excalidraw ("Create new drawing and embed into active document"); it lands in
     assets/ with an SVG export beside it. Flows and state machines: a mermaid block instead. -->

Board status flow:

```mermaid
stateDiagram-v2
    direction LR
    [*] --> Backlog: publish-milestone
    Backlog --> Draft: feature-start
    Draft --> Ready: publish-plan
    Ready --> In_progress: first chain preflight
    In_progress --> In_review: last chain wrap-up
    In_review --> Done: feature-finish
```

## Open questions

<!-- Anything you already know is undecided. The planner will grill you on the rest. -->

None — settled in the Decisions table of [[specs/orchestrator_v3/plan|plan]].

## Decisions

Settled during planning — see the **Decisions** list of links in [[specs/orchestrator_v3/plan|plan]] beside this note.
