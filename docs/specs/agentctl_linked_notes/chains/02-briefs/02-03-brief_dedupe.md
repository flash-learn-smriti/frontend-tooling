---
id: 02-03
title: "A note the brief already inlined is not repeated"
packages: [tool/agentctl]
tdd: strict
decisions: [D15]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/step_brief.dart
stubs: |
  // lib/src/agents/domain/step_brief.dart — not a tdd-stub: stepContext and
  // linkedNotesSection keep working; the skip and the inlined paths are new.
tests:
  - file: tool/agentctl/test/agents/domain/step_brief_dedupe_test.dart
    cases:
      - "the Linked notes section drops a note the Decisions section rendered (A16)"
      - "the Linked notes section drops a note the acceptance section rendered, keeping the others in order (A16)"
      - "an inlined note's path appears once however many sections hold it (A16)"
      - "a format-3 step's Linked notes section and inlined list are unchanged (A17)"
passes_at_red:
  - "a format-3 step's Linked notes section and inlined list are unchanged (A17)"
exemplar: tool/agentctl/test/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/agents/domain/step_brief_dedupe_test.dart test/orchestrator_units_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a brief inlines each note once"
---
# 02-03 · One copy per note

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]].

## Goal

A note the Decisions or acceptance section already holds is not inlined a second time under
Linked notes, and its path reaches `inlined` once (A16).

## Do

- `lib/src/agents/domain/step_brief.dart`: give `linkedNotesSection` a
  `{Set<String> skip = const {}}` parameter that drops those note names, and pass the names
  rendered by the Decisions and acceptance sections; the remaining notes keep their
  first-appearance order.
- Add every note rendered in those two sections to `inlined` through the existing `whole`
  helper, keeping its `isProtectedPath` condition, so a note that is both rendered and linked is
  listed once.
- Tests reuse the in-memory harness and the fixtures of 02-02 (`planStep`, `writeStep`,
  `role('implementer')`, `const Budgets()`); the step file links
  `[[specs/topic/notes/d2_rollout]]` and `[[specs/topic/notes/a3_x]]` as well as naming and
  citing them, and links a third note it neither names nor cites.
- Assert on the `### <name>` heading `linkedNotesSection` renders, not on the body text alone,
  and on `stepContext(...).inlined` for the paths.

## Don't

- Don't render the sections differently here: 02-02 owns their titles and bodies.
- Don't drop a linked note the two sections did not render, and don't change `inlined` for the
  step file, `read:` entries or the frozen tests.
