---
tags:
  - spec
topic: agentctl_linked_notes
format: 4
---
# Agentctl linked notes — plan

Requirement: [[specs/agentctl_linked_notes/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]]. Builds on [[specs/agentctl_dep/plan|agentctl_dep]]
([[specs/agentctl_dep/notes/format_3|format 3]], the Versions table) and on the spec notes the
brief builder already inlines.

Chains 01 and 02 are agent chains on `tool/agentctl` under `self_hosting: true`; chain 03 is a
[[specs/agentctl_linked_notes/notes/human_chain|human chain]] for `docs/` and `.claude/` and
runs last, so the skill never promises a format the installed gates still reject (D16). Every
agent run executes the trusted root, so this plan itself is format 3 and its own steps are
judged by today's rules (D20).

- The switch: [[specs/agentctl_linked_notes/notes/format_4|format 4]].
- The notes: [[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]],
  [[specs/agentctl_linked_notes/notes/decision_note|decision note]],
  [[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]].
- The rules: [[specs/agentctl_linked_notes/notes/note_ids|note ids]],
  [[specs/agentctl_linked_notes/notes/copied_line|copied line]].

## Decisions

- [[specs/agentctl_linked_notes/notes/d1_rollout|D1 — Rollout]]
- [[specs/agentctl_linked_notes/notes/d2_old_forms|D2 — Old forms]]
- [[specs/agentctl_linked_notes/notes/d3_note_names|D3 — Note names]]
- [[specs/agentctl_linked_notes/notes/d4_loader|D4 — Loader]]
- [[specs/agentctl_linked_notes/notes/d5_note_shape|D5 — Note shape]]
- [[specs/agentctl_linked_notes/notes/d6_step_keys|D6 — Step keys]]
- [[specs/agentctl_linked_notes/notes/d7_the_lists|D7 — The lists]]
- [[specs/agentctl_linked_notes/notes/d8_kinds|D8 — Kinds]]
- [[specs/agentctl_linked_notes/notes/d9_ids|D9 — Ids]]
- [[specs/agentctl_linked_notes/notes/d10_citation_surface|D10 — Citation surface]]
- [[specs/agentctl_linked_notes/notes/d11_messages|D11 — Messages]]
- [[specs/agentctl_linked_notes/notes/d12_orphans|D12 — Orphans]]
- [[specs/agentctl_linked_notes/notes/d13_dangling_links|D13 — Dangling links]]
- [[specs/agentctl_linked_notes/notes/d14_copy_check|D14 — Copy check]]
- [[specs/agentctl_linked_notes/notes/d15_brief_sections|D15 — Brief sections]]
- [[specs/agentctl_linked_notes/notes/d16_chains|D16 — Chains]]
- [[specs/agentctl_linked_notes/notes/d17_self_hosting|D17 — Self hosting]]
- [[specs/agentctl_linked_notes/notes/d18_planning_md|D18 — planning.md]]
- [[specs/agentctl_linked_notes/notes/d19_versions|D19 — Versions]]
- [[specs/agentctl_linked_notes/notes/d20_this_plan|D20 — This plan]]
- [[specs/agentctl_linked_notes/notes/d21_reviewer_pointer|D21 — Reviewer pointer]]
- [[specs/agentctl_linked_notes/notes/d22_chain_issue|D22 — chain_issue]]
- [[specs/agentctl_linked_notes/notes/d23_test_harness|D23 — Test harness]]

## Facts found while planning

- `plan-check` is `PlanCheckCommand` → `planCheck` → `planIssuesAtBase` → `planIssues`
  (`tool/agentctl/lib/src/plan/domain/plan_rules.dart:32`). `format3Issues` hangs off
  `plan.format >= 3` at `plan_rules.dart:65`; there is no upper bound, and `format:` is parsed
  in `Plan.load` (`lib/src/spec.dart:106`), defaulting to 1.
- `Plan.decisions` is filled by the row regex `_decisionRow` (`lib/src/spec.dart:16`, applied at
  `:105`) over the whole plan.md, and used only by `step_rules.dart:48` ("decision $d is not in
  plan.md"). Nothing else reads it.
- Acceptance examples are never validated today: `citedExamples` and `acceptanceLines`
  (`lib/src/plan/domain/spec_text.dart:23,39`) only feed briefs and `chain_issue.dart:51`, and an
  unknown id is silently dropped.
- The identifier rule is `identifierIssues` (`lib/src/plan/domain/identifier_rules.dart:16`): it
  builds its own bodies map at `:19-30`, exempts a spec with no `notes/` folder at `:18`, needs
  three files at `:41`, and detects a link with a plain `String.contains` at `:44`.
- `kind:` is validated nowhere. `docs_check.dart:182` checks frontmatter only for
  `docs/sources/` and `docs/milestones/` (`:184-186`), and the only `kind` allow-list is
  `_sourceKinds` (`:25`). The six values are documented in `docs/guides/documentation.md:58`
  and `docs/_templates/spec_note.md:5`; `documentation.md:80` also forbids a wikilink in the
  first cell of a Decisions row, which format 4 retires.
- docs-check resolves wikilinks (`_checkLinks`, `lib/src/commands/docs_check.dart:230`) and
  reports "does not resolve", "is ambiguous" and "has no heading"; a bare name that matches two
  files is ambiguous, which is why a spec note must never be named after a template
  (`docs/_templates/spec_note.md` plus a `notes/spec_note.md` would break
  `docs/guides/planning.md:68`). `docs_check.dart` is 355 lines against the 400-line cap.
- One brief builder serves every role: `stepContext`
  (`lib/src/agents/domain/step_brief.dart:53`), with the Decisions section at `:101`, the
  acceptance section at `:105`, the linked notes at `:109` and `inlined` built at `:68-98`. The
  roles that call it: implementer, test-writer, red-fix, check fixer, lint-fixer, arbiter
  (`chain/presentation/agents/arbiter.dart:112`) and `probe-context`.
- The spec-reviewer does **not** call `stepContext`: `_reviewStep`
  (`lib/src/chain/presentation/review/review_pipeline.dart:206-246`) points at `plan.md` and
  `requirements.md` by path (`:230-241`), and `prompts/spec-reviewer.md:4,8` tells it to read
  them. Quality-reviewer, skeptic and finding-fixer are path pointers too.
- `briefTokens` and `testWriterBriefTokens` (`step_brief.dart:174,197`) measure
  `stepContext().text.length`, so plan-check counts whatever the brief inlines
  (`step_size_rules.dart:108-122`, `budgets.brief_tokens` = 15000, `config.yaml:16`).
- `role(name)` (`lib/src/orchestrator/roles.dart:253`) is a pure map lookup and `stepContext`
  touches the disk only through the workspace, so a brief can be built over an in-memory
  workspace; `MemoryFileStore` implements `list` (`lib/src/workspace/data/memory_file_store.dart:134`).
- `stepIssues` requires a non-empty `packages:` (`step_rules.dart:37`) and
  `stepVersionIssues` requires `version:` on a chain's first step per package
  (`lib/src/plan/domain/version_rules.dart:7`), so the docs-only chain still names
  `tool/agentctl` and still bumps it.
- Entities in `plan/domain/entities/` are freezed (`package_baseline.dart:10`); `test/_fixture.dart`
  holds `plan2`, `stepFile2` and `planIssuesOf`, and `test/support/plan_builders.dart` holds
  `planStep`/`planOf`, which hardcodes `format: 3`.
- `tool/agentctl/pubspec.yaml` is at `0.81.12`.

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.81.12 | 0.82.0 | 01-01 |
| tool/agentctl | 0.82.0 | 0.83.0 | 02-01 |
| tool/agentctl | 0.83.0 | 0.83.1 | 03-01 |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-note_rules` | The notes a spec holds and everything plan-check demands of them | `tool/agentctl` |
| 02 | `chains/02-briefs` | Briefs, the chain sub-issue and the spec-reviewer resolve the notes | `tool/agentctl` |
| 03 | `chains/03-human_docs` | Templates, the two guides, the skill and the critic (human) | `tool/agentctl` |

**01 — note rules**

- `01-01-linked_note.md` — `LinkedNote`, `specNotes` and `specBodies` (A1, A2, A3).
- `01-02-note_rules.md` — tags, topic, kind, id shape and id uniqueness (A4, A5, A6).
- `01-03-note_ids.md` — `decisions:` and cited ids resolve against the notes (A7, A8).
- `01-04-note_links.md` — dangling note links and orphan behaviour and decision notes (A9, A10).
- `01-05-copied_line.md` — a note's prose copied into a spec file (A11).
- `01-06-format_4.md` — `format4Issues`, the old-form rejections and the wiring (A12, A13).
- `01-07-shared_bodies.md` — the identifier rule reads the shared bodies map (refactor).

**02 — briefs**

- `02-01-note_text.md` — resolving ids to notes and rendering their sections (A14, A15).
- `02-02-brief_sections.md` — the brief's Decisions and acceptance sections (A14, A15, A17).
- `02-03-brief_dedupe.md` — Linked notes and `inlined` hold each note once (A16, A17).
- `02-04-chain_issue.md` — the chain sub-issue's acceptance section (A18).
- `02-05-reviewer_pointer.md` — the spec-reviewer's pointer and its prompt (A19).

**03 — human docs**

- `03-01-templates.md` — the behaviour and decision templates and the requirements template
  (A20).
- `03-02-planning_guide.md` — `docs/guides/planning.md` (A21).
- `03-03-skill_and_critic.md` — the `/plan-feature` skill and the `plan-critic` agent (A21).

## Feature-wide rules

- Each new rule is a pure function returning `List<String>` of issues, each prefixed with the
  path it is about, in the shape `format3Issues` composes (D11).
- No step changes a format-3 code path: the table and bullet readers stay, and every new branch
  hangs off `plan.format >= 4`.
- A step's tests name the shared builders of D23 rather than growing a private copy.
