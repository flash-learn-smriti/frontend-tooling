---
tags:
  - spec
topic: agentctl_linked_notes
format: 3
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

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Rollout | `format: 4` in plan.md's frontmatter is the switch: a format-4 spec keeps every format-3 rule and adds the note rules. Today's plan-check has no upper bound on `format:`, so nothing in flight is disturbed. (user) |
| D2 | Old forms | At format 4 a Decisions table row in plan.md and an inline `- **A1** — …` bullet in requirements.md are each rejected, so no spec sits half-migrated. (user) |
| D3 | Note names | A behaviour note is `a<n>_<slug>.md` and a decision note `d<n>_<slug>.md`; the id is resolved from the frontmatter `id:`, never from the file name. (user) |
| D4 | Loader | One reader for a spec's notes and prose — `specNotes` and `specBodies` — and the identifier rule moves onto the same bodies map rather than keeping its own. *(planner)* |
| D5 | Note shape | A decision note's H1 is `# D2 · <topic>` and its body ends with the attribution a table row carries today (`(user)`, `(user: no objection)`, `*(planner)*`); a behaviour note's body is free prose, no longer one bullet. *(planner)* |
| D6 | Step keys | A step keeps `decisions: [D22]` and keeps citing `(A3)` in a test case name; no new frontmatter key. *(planner)* |
| D7 | The lists | requirements.md's `## Acceptance examples` and plan.md's `## Decisions` become bullet lists of one link each, the alias starting with the id. *(planner)* |
| D8 | Kinds | plan-check validates every note of the spec — `tags: spec-note`, `topic:`, and `kind:` among entity, component, rule, term, behaviour, decision — which nothing checks today. (user) |
| D9 | Ids | A behaviour note needs `id: A<n>`, a decision note `id: D<n>`, any other kind none, and no two notes of a spec share an id. (user) |
| D10 | Citation surface | A cited A-id is resolved from the whole step file, the surface the brief inlines from, not only from the test case names, so a cited id can never silently inline nothing. *(planner)* |
| D11 | Messages | Every issue text is exactly the one its note gives; tests assert them with `contains`. *(planner)* |
| D12 | Orphans | Every behaviour note must be linked from requirements.md and every decision note from plan.md; an unlinked entity, component, rule or term note stays legal. (user) |
| D13 | Dangling links | plan-check reports a note link of the spec that resolves to no file, in requirements.md, plan.md or a step body. Format-4 only, because docs-check already covers the whole vault. *(user; the format gating: planner)* |
| D14 | Copy check | Every kind of note is scanned, prose only, trimmed and whitespace-collapsed, 40 characters or more. *(user; the comparison surface: planner)* |
| D15 | Brief sections | At format 4 the Decisions and acceptance sections hold the notes' bodies; a note inlined there is not repeated under Linked notes and its path is listed once in `inlined`. *(user: the dedupe; planner: the layout)* |
| D16 | Chains | Three chains, the human one last: 01 the rules, 02 the briefs, 03 the docs, templates and skill. (user) |
| D17 | Self hosting | `self_hosting: true` is added to requirements.md while planning and `publish-plan` commits it; no `coverage_floor:`, so agentctl coverage stays report-only as for agentctl_dep. *(planner)* |
| D18 | planning.md | Chain 03 rewrites `docs/guides/planning.md`'s spec-folder, plan.md and step-frontmatter passages; `docs/workflow/*` stays out of this feature. (user) |
| D19 | Versions | One version per chain for `tool/agentctl`: minor, minor, then a patch for the docs-only chain. *(planner)* |
| D20 | This plan | Format 3 in the old style, because the agents run the trusted root, which judges a format-4 plan as format 3. *(planner)* |
| D21 | Reviewer pointer | The spec-reviewer's pointer at the spec becomes a pure function so it is testable, and `prompts/spec-reviewer.md` names the notes. The quality-reviewer, skeptic and finding-fixer briefs are unchanged. *(planner)* |
| D22 | chain_issue | `_acceptanceFor` becomes a public `chainAcceptance` so its format-4 branch is testable without GitHub. *(planner)* |
| D23 | Test harness | The new rules are pure functions tested without a temp directory, a git repository or a process: `noteOf`, `planOf(format:)`, `planStep(decisions:, cases:)` and `writeStep` in `test/support/plan_builders.dart` are the shared builders, an in-memory workspace serves where a `Workspace` is needed, and `plan4` in `test/_fixture.dart` is for the wiring step 01-06 alone. Every step that needs no temp directory carries `forbid_tests:` against one. *(planner)* |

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
