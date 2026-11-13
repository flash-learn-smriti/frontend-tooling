---
tags:
  - spec
topic: agentctl_finish
format: 4
---
# Agentctl finish — plan

Requirement: [[specs/agentctl_finish/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (`spec_notes_migration`).

Chain 01 is an agent chain on `tool/agentctl` under `self_hosting: true` (D1); it builds
[[specs/agentctl_finish/notes/migrate_notes|migrate-notes]] bottom-up. Chain 02 is a
[[specs/agentctl_finish/notes/human_chain|human chain]] for `justfile` and `docs/` that runs it on
all 18 finished specs, one commit each.

- What it reads: [[specs/agentctl_finish/notes/old_forms|old forms]],
  [[specs/agentctl_finish/notes/old_entry|OldEntry]].
- What it writes: [[specs/agentctl_finish/notes/migrated_note|MigratedNote]],
  [[specs/agentctl_finish/notes/note_migration|NoteMigration]],
  [[specs/agentctl_finish/notes/copied_line|copied line]].
- How it is judged: [[specs/agentctl_finish/notes/note_rules|note rules]].

## Decisions

- [[specs/agentctl_finish/notes/d1_self_hosting|D1 — Self hosting and the coverage floor]]
- [[specs/agentctl_finish/notes/d2_note_rules_decide|D2 — The note rules decide the exit]]
- [[specs/agentctl_finish/notes/d3_no_finish_hook|D3 — No feature-finish hook]]
- [[specs/agentctl_finish/notes/d4_foreign_ids|D4 — Foreign ids are edited by hand]]
- [[specs/agentctl_finish/notes/d5_commit_per_spec|D5 — One commit per spec]]
- [[specs/agentctl_finish/notes/d6_copy_rule|D6 — Copies by plan-check's rule]]
- [[specs/agentctl_finish/notes/d7_old_entries|D7 — What counts as an old entry]]
- [[specs/agentctl_finish/notes/d8_note_shape|D8 — Note shape]]
- [[specs/agentctl_finish/notes/d9_rewrites|D9 — Rewrites in place]]
- [[specs/agentctl_finish/notes/d10_all_or_nothing|D10 — All or nothing]]
- [[specs/agentctl_finish/notes/d11_merged_guard|D11 — The merged-PR guard]]
- [[specs/agentctl_finish/notes/d12_output|D12 — Output]]
- [[specs/agentctl_finish/notes/d13_out_of_scope|D13 — Out of scope]]
- [[specs/agentctl_finish/notes/d14_chains|D14 — Chains and versions]]
- [[specs/agentctl_finish/notes/d15_placement|D15 — Placement and property tests]]
- [[specs/agentctl_finish/notes/d16_not_topic_command|D16 — Not a trusted-root command]]
- [[specs/agentctl_finish/notes/d17_title_fallback|D17 — Title fallback]]

## Facts found while planning

Paths are under `tool/agentctl/` unless they start with `docs/`.

- The 18 old-format specs, all with a merged `feat-<t>` → `dev` PR on
  `flash-learn-smriti/smriti-frontend`: `agentctl_commands` #420, `agentctl_dep` #435,
  `agentctl_filesys` #333, `agentctl_linked_notes` #495, `agentctl_repo` #289,
  `agentctl_unit_tests` #454, `app_style_structure` #275, `break_chain_runner` #369,
  `custom_keybindings` #310, `custom_themes` #253, `edit_agentctl` #271, `export_data` #352,
  `general_settings` #233, `import_data` #396, `improve_identification` #178, `orchestrator_v3`
  #191, `settings_shell` #212, `sync_data` #480. `general_settings`, `improve_identification`,
  `orchestrator_v3` and `settings_shell` have no `format:` (format 1).
- All 18 write acceptance bullets as `- **A<n>** — …`, 507 in all, some wrapped with a
  two-space continuation; `custom_themes` ends each with `^a<n>` (its D37) and nothing links one.
  `improve_identification/requirements.md:93-96` and `plan.md:16-29` hold struck-through void
  entries. `agentctl_linked_notes/requirements.md:130` quotes a bullet inside backticks in prose.
- Every Decisions table has the header `| # | Topic | Decision |`; `agentctl_filesys/plan.md:61-66`
  has unescaped pipes inside wikilinks, `:75` inside backticks; `agentctl_dep/plan.md:61` escapes
  them. About 20 rows carry no who-settled marker (e.g. `break_chain_runner/plan.md:63`).
  `sync_data/requirements.md:469` has a `B1`–`B5` table that is not a Decisions table.
- No existing note name starts `a<digit>` or `d<digit>`; `improve_identification` has no `notes/`.
- Run through format 4 on a scratch copy (only `format:` raised), the note rules flag, beyond the
  inline forms the migration removes: 20 foreign cites in `agentctl_unit_tests` (e.g.
  `chains/04-agents_b/04-04-ladder_attempt.md:57`), 1 in `agentctl_commands`
  (`chains/09-gate_call/09-06-allowlist_cases_moved.md:28`), 1 in `break_chain_runner`
  (`chains/06-run_edges/06-03-preflight.md:31`), and 1 copied line in `general_settings`
  (`chains/01-reduce_motion_core/01-01-reduce_motion_preference.md`, from
  `notes/reduce_motion_cubit.md`). No old note fails the kind, tag or topic rules.
- A full `plan-check` today: `agentctl_commands`, `break_chain_runner`, `custom_keybindings` and
  `custom_themes` pass; the other 14 fail on retired format 1, step sizing, moved `read:` and
  `exemplar:` paths or version drift.
- `acceptanceBulletPattern` and `decisionRowPattern`: `lib/src/plan/domain/spec_text.dart:5,8`;
  `citedExamples` (`\bA(\d+)\b` over the whole step file): `spec_text.dart:30`.
- `format4Issues(ws, plan)`: `lib/src/plan/domain/format4_rules.dart:12`; it runs inside
  `planIssues` only when `plan.format >= 4` (`lib/src/plan/domain/plan_rules.dart:97`).
  `copiedLineIssues` and `_proseLines`: `lib/src/plan/domain/copy_rules.dart:12,36`.
- `specNotes` / `specBodies`: `lib/src/plan/domain/spec_notes.dart:11,27`; `LinkedNote.parse`:
  `lib/src/plan/domain/entities/linked_note.dart:24`; `setFrontmatterValue` returns a document
  without frontmatter unchanged: `lib/src/plan/domain/spec_docs.dart:154`.
- `Plan.load` throws `GateError('no such spec: …')` for a missing folder and records a missing
  `plan.md` as an issue without throwing: `lib/src/plan/domain/spec.dart:94-118`.
- The merged check `featureFinish` uses: `gh.findPr(head: featureBranch(topic), base: 'dev')`,
  then `pr == null || !pr.merged`: `lib/src/feature/presentation/feature_finish.dart:33-39`.
  `FakeGitHub.findPr` and `failures`: `test/support/fake_github.dart:43-99`.
- Commands: `GateCommand` (`lib/src/core/cli/agentctl_command.dart:28`) prints the result JSON
  and exits 0 or 1; a `GateError` exits 2 (`lib/src/core/cli/agentctl_runner.dart`).
  `lib/src/plan/presentation/commands/plan_check_command.dart` is the shape to copy; `test/core/cli/command_table_test.dart:86-88` pins 33 commands.
- `fuzz_support` depends on Flutter; no agentctl test imports it. Seeded `Random` loops are the
  property convention (`test/plan/domain/changed_lines_test.dart:29-31`).
- The agentctl suite with coverage on 2026-11-09: 9968 of 11100 lines (89.8 %); 12 tests failed
  under that load.
- `docs/specs/orchestrator_v4/` holds only audit notes `01_…` – `10_…`: no `plan.md` or
  `requirements.md`.

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.92.0 | 0.93.0 | 01-01 |
| tool/agentctl | 0.93.0 | 0.93.1 | 02-01 |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-command` | `agentctl migrate-notes`: parse, shape, rewrite, migrate, guard, register | `tool/agentctl` |
| 02 | `chains/02-migrate` | The recipe and docs, then every finished spec migrated (human) | `tool/agentctl` |

**01 — command**

- `01-01-old_examples.md` — `oldExamples` parses the acceptance bullets (A1, A2).
- `01-02-old_decisions.md` — `oldDecisions` parses the Decisions rows (A2, A3).
- `01-03-migrated_note.md` — `migratedNote` and `noteLink` (A1, A2, A3).
- `01-04-migrated_requirements.md` — `migratedRequirements` (A1, A5).
- `01-05-migrated_plan.md` — `migratedPlan` (A3).
- `01-06-copied_line_links.md` — `linkCopiedLines` and `proseLine` (A4).
- `01-07-note_migration.md` — `noteMigration` (A1, A3, A4, A6, A7).
- `01-08-migrate_notes.md` — `migrateNotes`, the gate function (A7–A10).
- `01-09-command.md` — the command class (A7, A8, A9).
- `01-10-registration.md` — the container registers it.

**02 — migrate (human)**

- `02-01-recipe_and_docs.md` — `just migrate-notes`, `AGENTS.md`, `planning.md`.
- `02-02-tooling_specs.md` — the ten tooling specs.
- `02-03-app_specs.md` — the eight app specs.
