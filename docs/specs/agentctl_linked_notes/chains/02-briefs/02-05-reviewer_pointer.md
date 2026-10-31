---
id: 02-05
title: "The spec-reviewer is pointed at the notes"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D21]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/note_text.dart
  - tool/agentctl/lib/src/chain/presentation/review/review_pipeline.dart
  - tool/agentctl/prompts/spec-reviewer.md
stubs: |
  // lib/src/plan/domain/note_text.dart
  /// Where the spec-reviewer finds what [step] cites: the note paths at
  /// format 4, else plan.md with the step's ids and requirements.md.
  String specPointer(
    Plan plan,
    Step step,
    List<LinkedNote> notes, {
    required Set<String> cited,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_text_test.dart
    cases:
      - "names the paths of the decision and behaviour notes the step cites at format 4 (A19)"
      - "names plan.md with the step's ids and requirements.md at format 3 (A19)"
      - "names requirements.md and plan.md alone when the step cites nothing (A19)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/note_text_test.dart test/prompts_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): point the spec-reviewer at the step's notes"
---
# 02-05 · The reviewer's pointer

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/note_ids|note ids]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]].

## Goal

The spec-reviewer, which reads the spec itself rather than getting a brief, is pointed at the
notes a step cites when the spec is format 4 (A19).

## Do

- `lib/src/plan/domain/note_text.dart`: `specPointer` of the stubs. At format 4 it names, in one
  sentence, the backticked paths of `notesWithIds(notes, step.decisions.toSet() ∪ cited)` and
  then `plan.requirements` and `<plan.dir>/plan.md` for anything else the reviewer needs; below
  format 4 it returns today's sentence — ``Decisions: `<dir>/plan.md`(this step: D1, D2).
  Requirements: `<dir>/requirements.md`.`` — unchanged, with the ids omitted when the step
  declares none.
- Keep the second sentence of today's pointer ("Read them for what the step file cites, not end
  to end.") in both branches.
- `lib/src/chain/presentation/review/review_pipeline.dart`: `_reviewStep` builds its `The spec`
  section from `specPointer`, with `specNotes(ws, plan)` at format 4 and `const []` below it and
  `cited: citedExamples(ws.read(s.path))`; the later-steps sentence stays as it is.
- `prompts/spec-reviewer.md`: say that the Decisions and acceptance examples it cites are the
  notes the brief names, or `plan.md` and `requirements.md` for an older spec; leave the finding
  fields, the report rules and every other line alone.
- Tests add the three cases to the existing note_text test file, building the notes with
  `noteOf` and the step — with its `decisions:` and its `(A3)` citation — with `planStep`.

## Don't

- Don't give the spec-reviewer a `stepContext` brief, and don't inline a note's body into its
  brief: it is a pointer, and the reviewer reads what it needs.
- Don't touch the quality-reviewer, skeptic or finding-fixer briefs or prompts.
