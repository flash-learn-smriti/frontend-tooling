---
id: 02-01
title: "Resolving ids to notes and rendering them"
packages: [tool/agentctl]
tdd: strict
version: 0.83.0
decisions: [D11, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/note_text.dart
stubs: |
  // lib/src/plan/domain/note_text.dart
  /// The notes whose `id` is in [ids], in ascending id order.
  List<LinkedNote> notesWithIds(List<LinkedNote> notes, Set<String> ids) =>
      throw UnimplementedError('tdd-stub');

  /// `### <id> · <name>` and the body of each note, blank-line separated;
  /// '' when there are none.
  String noteSections(List<LinkedNote> notes) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_text_test.dart
    cases:
      - "keeps only the notes whose id is wanted, by letter then number (A14)"
      - "ignores an id no note declares and a note with no id (A14)"
      - "renders each note under its id and name with its body whole (A15)"
      - "renders an empty string for no notes (A14)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/note_text_test.dart"
forbid: ['\bprint\(', 'dart:io']
commit: "feat(agentctl): resolve spec ids to notes and render them"
---
# 02-01 · Notes by id

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]].

## Goal

An id a step names or cites becomes the note that declares it, and a set of notes becomes the
markdown a brief inlines (A14, A15).

## Do

- `lib/src/plan/domain/note_text.dart`: `notesWithIds` and `noteSections` of the stubs.
- `notesWithIds` keeps a note whose `id` is non-null and in `ids`, sorted by the leading letter
  and then by the number after it, so `A2` precedes `A10` and both precede `D1`.
- `noteSections` renders `'### ${note.id} · ${note.name}\n\n${note.body}'` per note, joined by a
  blank line, with the bodies unchanged — blank lines, lists and fenced blocks included — and no
  fence of its own.
- Tests build the notes with `noteOf` from `test/support/plan_builders.dart`, using ids `A2`,
  `A10`, `D1`, a note with no id and a wanted id no note declares; one body spans two paragraphs
  so the rendering case can prove nothing is collapsed.

## Don't

- Don't read a file or take a `Workspace`: both functions are pure over the parsed notes.
- Don't filter by `kind` here; the callers pass the ids they resolved.
