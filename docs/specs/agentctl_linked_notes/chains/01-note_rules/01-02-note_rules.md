---
id: 01-02
title: "A spec note's tags, topic, kind and id"
packages: [tool/agentctl]
tdd: strict
decisions: [D8, D9, D11]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/note_rules.dart
stubs: |
  // lib/src/plan/domain/note_rules.dart
  /// The six kinds a spec note may declare.
  const noteKinds = {
    'behaviour',
    'component',
    'decision',
    'entity',
    'rule',
    'term',
  };

  /// Frontmatter problems of [notes]: tags, topic, kind, id shape, id clashes.
  List<String> noteIssues(Plan plan, List<LinkedNote> notes) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_rules_test.dart
    cases:
      - "reports a kind outside the six, naming all of them (A4)"
      - "reports a note without the spec-note tag and one whose topic is another spec's (A4)"
      - "reports a behaviour note with no id and a decision note whose id is not D and digits (A5)"
      - "reports an id on an entity, component, rule or term note (A5)"
      - "reports two notes of the spec declaring the same id, naming both paths (A6)"
      - "reports nothing for a well-formed behaviour, decision and term note (A4, A5, A6)"
exemplar: tool/agentctl/test/plan/domain/versions_table_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/note_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): plan-check judges a spec note's frontmatter"
---
# 01-02 · Note frontmatter

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/note_ids|note ids]] ·
[[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]].

## Goal

Every note of a spec declares the `spec-note` tag, its spec's topic, one of the six kinds, and
an id exactly when its kind takes one (A4, A5, A6).

## Do

- `lib/src/plan/domain/note_rules.dart`: `noteKinds` and `noteIssues` of the stubs, with the
  frontmatter messages of the note ids note, each prefixed with the note's `path` except the
  clash, which is prefixed with `plan.dir` and names both paths in path order.
- Order the issues note by note in the order `notes` arrives, with the id clashes last; a note
  with several problems reports one issue per problem.
- Judge `kind` against `noteKinds` sorted alphabetically in the message, `topic` against
  `plan.topic` (a null `topic` is a topic issue too), and an id against `RegExp(r'^A\d+$')` for
  a behaviour note and `^D\d+$` for a decision note.
- Tests build the notes with `noteOf` from `test/support/plan_builders.dart` and a plan from
  `planOf([])`; the clash case uses two notes, `a1_x` and `a1_y`, both with `id: A1`.

## Don't

- Don't resolve an id against a step or a link here: 01-03 and 01-04 do.
- Don't read a file: `noteIssues` takes the parsed notes and nothing else.
