---
tags:
  - spec
topic: agentctl_finish
status: In progress
created: 2026-11-09
issue: "[#268](https://github.com/flash-learn-smriti/smriti-frontend/issues/268)"
estimate_steps: 18
estimate_days: 2
self_hosting: true
coverage_floor: 89.8
planned_steps: 10
planned_days: 1
---
# Agentctl finish

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-11-09 |
| **Last updated** | 2026-11-09 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.6.0+3 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#268](https://github.com/flash-learn-smriti/smriti-frontend/issues/268) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_finish` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_finish` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_finish` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Command | Ready for review | 10 | 2026-11-09 |
| 02 | Migrate | Pending | 3 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Adds `agentctl migrate-notes <topic>`, a command that converts one old-format spec in
place: every `- **A<n>** —` line of `requirements.md` becomes a `behaviour` note and
every `D<n>` row of `plan.md`'s Decisions table a `decision` note under
`docs/specs/<topic>/notes/`, with `id:` in the frontmatter and the original text as the
body; the lines and rows are replaced by wikilinks; a step file's `decisions:` ids stay
and now resolve to the notes; a sentence copied verbatim into a step file or brief is
replaced by the link; and the command ends by running `plan-check` on the result. It is
idempotent, prints every file it changed, and refuses a spec whose feature PR into
`dev` is not merged (asked of `gh`) unless told `--force`; the Status cell and
`actual_days` are not trusted, since finished specs still read "In progress" today.
Two chains: chain 01 is the command, an agent chain in `tool/agentctl`; chain 02 is
`runner: human` and runs it on every finished spec (`settings_shell`,
`orchestrator_v3`, `general_settings` and whatever else has finished by then),
committing `docs/` with `just docs-check` clean — `custom_themes` included, which had already
finished, so `feature-finish` gets no hook (D3). Leaves out `orchestrator_v4`, which is an audit
folder, not a spec.

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. `agentctl migrate-notes <topic>` ([[specs/agentctl_finish/notes/migrate_notes|migrate-notes]])
   turns each acceptance bullet of the spec into a behaviour note and each Decisions row into a
   decision note ([[specs/agentctl_finish/notes/old_forms|old forms]],
   [[specs/agentctl_finish/notes/migrated_note|MigratedNote]]); A1, A2, A3.
2. The bullets and rows are replaced in place by links, `plan.md` becomes `format: 4`, and the
   requirements' Decisions sentence names the list of links; A1, A3, A5.
3. A spec line repeating a note's line is replaced by that note's link
   ([[specs/agentctl_finish/notes/copied_line|copied line]]); A4.
4. Running it again changes nothing; a conflict refuses before any write
   ([[specs/agentctl_finish/notes/note_migration|NoteMigration]]); A6, A7.
5. It refuses a folder that is not a spec, and a spec whose feature PR into `dev` is not merged
   unless given `--force`; A8, A9.
6. It ends by judging the result with the [[specs/agentctl_finish/notes/note_rules|note rules]],
   printing every changed file; A10.
7. Every finished spec is migrated, one commit each, with `just docs-check` clean
   ([[specs/agentctl_finish/notes/human_chain|human chain]]).

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about, one behaviour note each (template
     `spec_behaviour`), listed here as one link per note. The planner derives the rest with you,
     and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_finish/notes/a1_bullets_to_notes|A1 — Bullets become behaviour notes]]
- [[specs/agentctl_finish/notes/a2_void_entries|A2 — Void entries migrate verbatim]]
- [[specs/agentctl_finish/notes/a3_rows_to_notes|A3 — Rows become decision notes]]
- [[specs/agentctl_finish/notes/a4_copied_lines|A4 — Copied lines become links]]
- [[specs/agentctl_finish/notes/a5_decisions_sentence|A5 — The requirements' Decisions sentence]]
- [[specs/agentctl_finish/notes/a6_idempotent|A6 — A second run changes nothing]]
- [[specs/agentctl_finish/notes/a7_conflicts|A7 — A conflict writes nothing]]
- [[specs/agentctl_finish/notes/a8_merged_guard|A8 — Only a finished spec]]
- [[specs/agentctl_finish/notes/a9_not_a_spec|A9 — Not a spec]]
- [[specs/agentctl_finish/notes/a10_closing_check|A10 — The closing check]]

## States

- **Nothing to migrate** (already format 4): no file changes, exit 0 (A6).
- **Partly migrated by hand**, or a target note already there: identical content is fine, any
  other content refuses (A7).
- **Leftover note issues** (foreign ids, copies the rewrite cannot place): files are written,
  exit 1 listing them; fix by hand and re-run (A10).
- **Offline / `gh` failing**: refused unless `--force` (A8).
- **Spec without `notes/`** (`improve_identification`): the folder is created.
- **Hundreds of items**: `sync_data` has 63 examples and 48 decisions; all go in one run.

## Breakpoints

None: a CLI command and docs.

## Deletions and replaced behaviour

- The inline acceptance bullets and Decisions tables of the 18 finished specs (chain 02).
- `docs/guides/planning.md`: "Plans from before these workflows were retired …" gains how an old
  spec is migrated.
- Nothing in `tool/agentctl` is removed: format 3 keeps working for a plan in flight (D13).

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- agentctl's suite coverage stays at or above `coverage_floor`.

## Out of scope

<!-- What this change explicitly does not do. -->

- A `feature-finish` hook (D3): no old-format spec is left in flight.
- Removing format-3 parsing, `--dry-run`, renumbering ids, fixing old specs' stale non-note
  `plan-check` issues, `orchestrator_v4` (D13).

## Wireframes

None.

## Open questions

None left; see the decisions.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
