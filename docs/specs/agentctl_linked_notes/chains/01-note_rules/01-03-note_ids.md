---
id: 01-03
title: "A step's decisions and citations resolve to notes"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D9, D10, D11]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/note_id_rules.dart
  - tool/agentctl/lib/src/plan/domain/step_rules.dart
stubs: |
  // lib/src/plan/domain/note_id_rules.dart
  /// Ids a step names in `decisions:` or cites in its file that no note of
  /// the spec declares.
  List<String> noteIdIssues(Workspace ws, Plan plan, List<LinkedNote> notes) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_id_rules_test.dart
    cases:
      - "reports a decisions: id that no decision note of the spec declares (A7)"
      - "reports nothing for a decisions: id a decision note declares (A7)"
      - "stepIssues stops reporting the plan.md decision message at format 4 and keeps it at format 3 (A7)"
      - "reports an id cited in a test case name that no behaviour note declares (A8)"
      - "reports nothing for a cited id a behaviour note declares (A8)"
exemplar: tool/agentctl/test/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/note_id_rules_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): step ids resolve against the spec's notes"
---
# 01-03 · Ids a step names

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/note_ids|note ids]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]].

## Goal

At format 4 a step's `decisions:` ids and the ids its file cites resolve against the spec's
decision and behaviour notes, and the table-row check steps aside (A7, A8).

## Do

- `lib/src/plan/domain/note_id_rules.dart`: `noteIdIssues` of the stubs, with the two id
  messages of the note ids note, each prefixed `'${step.path}: '`. Collect the declared ids from
  the notes whose `kind` is `decision` and `behaviour`; take the cited ids from
  `citedExamples(ws.read(step.path))` and the named ones from `step.decisions`.
- Walk the steps in plan order, and within a step report the `decisions:` ids in their declared
  order before the cited ones in ascending numeric order; skip a step whose file does not exist.
- `lib/src/plan/domain/step_rules.dart`: run the `plan.decisions` loop only while
  `plan.format < 4`, leaving its message and every other rule of the function untouched.
- Tests build each plan with `planOf` and each step with `planStep`, giving it
  `decisions: [D22]` and a case citing `(A3)`, and write its file into an in-memory workspace
  with `writeStep`; notes come from `noteOf`.
- Tests cover `stepIssues(ws, plan, step, expectedId: '01-01')` at format 3 and format 4 for a
  step declaring `decisions: [D1]` against a plan with no table row.

## Don't

- Don't make the format-3 message conditional on anything but the format: a format-2 or
  format-3 plan must still report `decision D1 is not in plan.md` exactly as it does today.
- Don't validate a note's own frontmatter here (01-02 does) and don't resolve links (01-04).
