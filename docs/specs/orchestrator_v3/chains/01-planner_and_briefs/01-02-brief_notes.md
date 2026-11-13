---
id: 01-02
title: briefs inline linked notes and whole acceptance examples
goal: G1
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D5, D6]
read: [tool/agentctl/lib/src/orchestrator/briefs.dart, tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/test/orchestrator_units_test.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/briefs.dart
  /// Distinct note names linked under specs/<topic>/notes/ in [text], first-appearance order.
  List<String> linkedNotes(String text, String topic);
  /// Bodies (frontmatter stripped) of the notes [stepText] links; '' when none.
  String linkedNotesSection(Workspace ws, Plan plan, String stepText);
  /// Now returns each cited example with its continuation lines.
  String acceptanceLines(String requirements, Set<String> ids);
tests:
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "the brief inlines each linked note once, in first-appearance order (A4)"
      - "the brief does not inline guide or other vault links (A4)"
      - "a note linked only from another note is not inlined (A5)"
      - "an inlined note has its frontmatter stripped"
      - "a link to a note that does not exist is not inlined"
      - "an acceptance example keeps its continuation lines and stops before the next (A6)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): briefs inline linked spec notes"
---
# 01-02 · Linked notes in briefs

Part of [[specs/orchestrator_v3/plan|plan]] · goal G1 · rules in [[specs/orchestrator_v3/notes/linked_notes|linked notes]].

## Goal

An agent gets every spec note its step links, without opening files itself, and gets multi-line acceptance examples whole.

## Do

- `briefs.dart` `linkedNotes`: match `\[\[specs/<topic>/notes/([a-z0-9_-]+)(?:\\?[#|][^\]]*)?\]\]` (the optional backslash covers table links written `\|`); distinct, first-appearance order.
- `linkedNotesSection`: for each name whose file `docs/specs/<topic>/notes/<name>.md` exists, strip a leading `---…---` frontmatter block and emit `### <name>` + body; skip missing files silently (docs-check reports broken links).
- `stepContext`: add `('Linked notes (docs/specs/<topic>/notes/)', linkedNotesSection(ws, plan, stepText))` after the acceptance examples section. Depth 1 only: never scan the notes for further links.
- `acceptanceLines`: from a line matching `^\s*[-*]\s*\**(A\d+)\**` take that line plus following lines until a blank line, a heading, or the next list item (`^\s*[-*]\s`).
- `feature.dart` `_acceptanceFor`: drop its own regex loop and call `acceptanceLines` with the chain's cited ids, so chain issues get whole examples too.
- Extend the existing `group('briefs', ...)` in `orchestrator_units_test.dart`; build notes and requirements with `Fixture.create()` + `write`.

## Don't

- Don't inline links outside `docs/specs/<topic>/notes/` (guides are read on demand via `read:`).
- Don't change `decisionRows` or the step-file section.
