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

- **A1** — Given `` `DeckOptionsModel` `` appears in the bodies of requirements.md, plan.md and one step file and no mention links a note, when `plan-check` runs, then it fails naming the identifier and the 3 files.
- **A2** — Given the same spec where one mention is `[[specs/<t>/notes/deck_options_model|DeckOptionsModel]]` and that note exists, when `plan-check` runs, then the repeated-identifier rule passes.
- **A3** — Given an identifier in the bodies of only 2 files (and in `stubs:` / `tests:` of more), when `plan-check` runs, then the repeated-identifier rule passes.
- **A4** — Given a step linking note X twice, note Y once and the guide `[[testing]]`, when its brief is built, then a "Linked notes" section holds X and Y once each and no guide body.
- **A5** — Given note X links note Z, when the brief is built for a step linking only X, then Z's body is not in the brief.
- **A6** — Given acceptance example A2 spans 3 lines in requirements.md, when a step cites `(A2)`, then the brief holds all 3 lines and nothing of A3.
- **A7** — Given every step of chain 02 has `runner: human`, when `run-chain <t> 02` runs, then it exits non-zero with "chain 02 is run by hand" and creates no branch, PR or commit.
- **A8** — Given a chain mixing `runner: human` and agent steps, when `plan-check` runs, then it fails.
- **A47** — Given a `tdd: characterize` step whose cases all exist and pass, when the red gate runs, then it passes and the run goes on to polish with no green phase.
- **A48** — Given a `tdd: characterize` step with a failing case, when the red gate runs, then the run halts with the failing case names and output and no implementer is launched.
- **A49** — Given a `tdd: characterize` step that declares `stubs:`, when `plan-check` runs, then it fails; given its red changes a file under `lib/`, when the red gate runs, then it fails naming the file.

### Stacked chains

- **A9** — Given chain 01's PR is ready and not merged, when chain 02's preflight runs, then `feat-t--02` is created from `origin/feat-t--01` and its PR targets `feat-t--01`.
- **A10** — Given chain 01's PR is draft (not ready, not merged), when chain 02's preflight runs, then it stops and prints chain 01's PR URL.
- **A11** — Given chain 01 merged into `feat-t` with a merge commit, when restack runs, then chain 02's PR base becomes `feat-t`, `origin/feat-t` is merged into `feat-t--02`, and every push is a fast-forward.
- **A12** — Given chain 01 was squash-merged, when restack runs, then it halts telling you to use a merge commit, and nothing is pushed.
- **A13** — Given chain 01's PR was closed without merging, when restack or preflight runs, then it halts.
- **A14** — Given an `Agent-Phase: human` fix pushed to `feat-t--01` after chain 02 started, when restack runs at the next chain boundary, then `feat-t--01` is merged into `feat-t--02`; on a conflict the merge is aborted, the run halts and nothing is pushed.
- **A15** — Given chains 01–03 with 01 ready, when `feature-run` runs, then it runs 02 then 03; if 02 halts, 03 never starts and the exit code is non-zero; re-running resumes 02 at its unfinished phase.
- **A16** — Given every chain is ready or merged, when `feature-run` runs, then no agent is launched and it exits 0.
- **A17** — Given chain 02's PR merged into `feat-t--01` while 01 is unmerged, when restack runs, then it halts.

### Milestones, board and estimates

- **A18** — Given a milestone note with 3 features, one `issue: 163`, when `publish-milestone` runs, then the milestone is created, 2 issues are created with their briefs as bodies, #163 is reused, all 3 carry the milestone and are on the board, the 2 new ones as Backlog and #163 keeping its status.
- **A19** — Given nothing changed, when `publish-milestone` runs again, then it makes zero create calls.
- **A20** — Given a feature removed from the note, when `publish-milestone` runs, then it reports "#n is in the milestone but not in the note" and closes nothing.
- **A21** — Given B has `depends_on: [A]`, when `publish-milestone` runs, then B's issue is blocked by A's.
- **A22** — Given a dependency cycle A→B→A in the note, when `publish-milestone` runs, then it fails before any GitHub call.
- **A23** — Given the board lacks a Status option a command needs, when any board-writing command runs, then it fails naming the missing option before its first GitHub write.
- **A24** — Given #n is blocked by open #m, when `feature-start ISSUE=n` runs, then it refuses, lists #m and creates no worktree; with `FORCE=1` it proceeds and records "forced past #m" in the requirements metadata.
- **A25** — Given #n has milestone M and a brief, when `feature-start` runs, then Overview holds the brief, the `**Milestone**` row reads M and the card is Draft.
- **A26** — Given #n has no milestone, when `feature-start` runs, then the `**Milestone**` row reads `—` and no milestone is set anywhere.
- **A27** — When `publish-plan` runs, then the card is Ready; the milestone stays on the feature issue alone — the feature PR and chain sub-issues never get it, so its progress counts features.
- **A28** — When a chain preflight opens its PR, then the PR gets no milestone and the card is In progress.
- **A29** — Given another chain is not yet ready, when a chain's wrap-up runs, then the card stays In progress; when the last unready chain wraps up, the card is In review.
- **A50** — Given the main checkout is not on `dev`, or has uncommitted changes other than the milestone note, when `publish-milestone` runs, then it refuses before any commit or GitHub call.
- **A30** — When `feature-finish` runs, then the card is Done; if the issue is not on the board, any status write adds it first.
- **A41** — Given chains 01–03, when `publish-plan` runs, then #02 is blocked by #01 and #03 by #02, and a second run adds no duplicate links.
- **A42** — Given a feature estimated at 15–25 steps, P1, `steps_per_day: 10`, when `publish-milestone` runs, then Size is L, Estimate is 3 days and Priority is P1.
- **A43** — Given A (3 days) then B depending on A (2 days) with `start: 2026-10-01`, when `publish-milestone` runs, then A is 10-01→10-03, B is 10-04→10-05 and the milestone is due 10-05.
- **A44** — Given a plan with 23 steps, when `publish-plan` runs, then `planned_steps: 23` and `planned_days: 3` are written and the board Estimate is 3.
- **A45** — Given the first preflight at 10-01 09:00 and the last wrap-up at 10-03 21:00 for 23 steps, when the card moves to In review, then `actual_days: 2.5` and `steps_per_day_actual: 9.2` are written and the issue comment reports 0.5 days ahead of plan.
- **A46** — Given 2 finished features, when `agentctl estimates` runs, then it reports their median and says to keep the configured value; given 3 or more, it recommends the measured median.

### Property-based tests

- **A31** — Given `fuzzProperty` with no config, when a property runs twice, then it runs exactly 100 cases and generates the same sequence both times.
- **A32** — Given any list of 1–10 positive durations in whole milliseconds up to 365 days, when formatted then parsed, then the list is unchanged; `[500ms]` → `"0.5s"` → `[500ms]`, `[1500ms]` → `"1.5s"`.
- **A33** — Given any value of each `flash_card` JSON converter type, `fromSql(toSql(x)) == x`; likewise `UtcDateTimeConverter` at its stored precision, `VariantContent` and `FsrsCard` / `ReviewLog` JSON.
- **A34** — Given any card state and rating sequence, FSRS keeps stability ≥ its minimum, difficulty in [1, 10], retrievability in [0, 1], and the same seed gives the same result.
- **A35** — Given any inputs, `LoadBalancer.findInterval` lies in [lower, upper] and `cappedDueCount` in [0, available].
- **A36** — Given any string `s`, each `core` sanitizer and `comparisonKey` is idempotent: `f(f(s)) == f(s)`.
- **A37** — Given any query string, `search_dao` and `browse_dao` searches never throw, and a literal substring of ≥ 3 characters of an inserted card's text always finds that card.
- **A38** — Given any valid card or note, `card_dao` / `note_dao` insert-then-read returns an equal value.
- **A39** — Given a DAO returns `Left(StorageException)` of any kind and cause, the card, deck and note repositories' insert, fetch, update, delete and save paths named in their step return `Left(Failure)` and never throw; `DeckOptionsRepository`'s specific causes still map to their specific failures.
- **A40** — Given any auth DTO, `toEntity` preserves every field.
- **A51** — Given `'a. .'`, `comparisonKey` returns `'a'`, the same as for `'a.'`.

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

Settled during planning — see the **Decisions** table in [[specs/orchestrator_v3/plan|plan]] beside this note.
