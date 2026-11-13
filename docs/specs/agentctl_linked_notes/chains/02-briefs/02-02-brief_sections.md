---
id: 02-02
title: "The brief's Decisions and acceptance sections at format 4"
packages: [tool/agentctl]
tdd: strict
decisions: [D10, D15]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/step_brief.dart
stubs: |
  // lib/src/agents/domain/step_brief.dart — not a tdd-stub: stepContext keeps
  // its signature and its format-3 behaviour; the format-4 branches are new.
tests:
  - file: tool/agentctl/test/agents/domain/step_brief_notes_test.dart
    cases:
      - "the Decisions section holds each named decision note's body and no table at format 4 (A14)"
      - "a step naming no decision has no Decisions section at format 4 (A14)"
      - "the acceptance section holds the whole body of each cited behaviour note (A15)"
      - "a format-3 step still gets the plan.md table rows and the requirements.md bullets (A17)"
passes_at_red:
  - "a step naming no decision has no Decisions section at format 4 (A14)"
  - "a format-3 step still gets the plan.md table rows and the requirements.md bullets (A17)"
exemplar: tool/agentctl/test/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/agents/domain/step_brief_notes_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): briefs inline a step's decision and example notes"
---
# 02-02 · The brief's note sections

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]].

## Goal

At format 4 every brief carries the bodies of the decision notes the step names and the
behaviour notes it cites, and a format-3 brief is unchanged (A14, A15, A17).

## Do

- `lib/src/agents/domain/step_brief.dart`: in `stepContext`, read the spec's notes once with
  `specNotes(ws, plan)` when `plan.format >= 4` and `const []` below that.
- At format 4 the Decisions section is `noteSections(notesWithIds(notes, step.decisions.toSet()))`
  under the title `Decisions this step cites (notes/)`, and the acceptance section is
  `noteSections(notesWithIds(notes, citedExamples(stepText)))` under
  `Acceptance examples it cites (notes/)`; below format 4 both titles and both bodies stay
  exactly as they are, and `sections()` keeps dropping an empty one.
- Tests build an in-memory workspace (`Workspace('/w', RecordingShell(), files:
  MemoryFileStore())`), take the step and its file from `planStep` and `writeStep`
  (`test/support/plan_builders.dart`), and call `stepContext` with `role('implementer')`
  (`src/orchestrator/roles.dart`) and `const Budgets()`
  (`src/chain/domain/entities/budgets.dart`).
- Fixtures: a step with `decisions: [D2, D3]` and a case citing `(A3)`; notes `d2_rollout`,
  `d3_x` and `a3_x` whose bodies hold two paragraphs; the format-3 case writes plan.md with a
  `| D1 | x | y |` row, requirements.md with an `- **A3** — …` bullet and a step naming `[D1]`.

## Don't

- Don't dedupe the Linked notes section or touch `inlined` here: 02-03 does both.
- Don't change the section order, the step-file section, the `read:`, files, frozen-test,
  exemplar, harness or lessons sections.
- Don't resolve an id from the test case names only: `citedExamples` over the whole step file is
  the surface, so a step that mentions `A3` in its **Do** gets it too.
