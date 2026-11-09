---
id: 01-03
title: Shape one entry into a note
packages: [tool/agentctl]
tdd: strict
decisions: [D8, D17, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/migrated_note.dart
  - tool/agentctl/lib/src/plan/domain/migrated_notes.dart
stubs: |
  // entities/migrated_note.dart — freezed, exactly as the MigratedNote note shows, with its generated part.
  // migrated_notes.dart
  MigratedNote migratedNote(String topic, OldEntry entry) => throw UnimplementedError('tdd-stub');
  String noteLink(String topic, MigratedNote note) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/migrated_notes_test.dart
    cases:
      - "a bullet's note is named, filled and linked exactly as A1 shows (A1)"
      - "a row's note takes its title from the topic cell and its body from the decision (A3)"
      - "a bullet's title is its words before the first comma, at most six, without markdown or trailing punctuation (A1)"
      - "a struck-through bullet and row lose ~~ in the title only (A2)"
      - "a title with no letter or digit is the id, and an empty slug names the file by the id alone (A1)"
      - "over 200 seeded random titles the slug is lower snake case of at most six parts (A1)"
exemplar: tool/agentctl/test/plan/domain/changed_lines_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/migrated_notes_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): shape an old entry into a note"
---
# 01-03 · Migrated note

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrated_note|MigratedNote]] · [[specs/agentctl_finish/notes/old_entry|OldEntry]].

## Goal

`migratedNote` turns one `OldEntry` into its note's name, title and full content, and `noteLink` gives its link (A1, A2, A3).

## Do

- Create the freezed `MigratedNote` as its note shows, in `lib/src/plan/domain/entities/migrated_note.dart`.
- `migratedNote`: the kind is `behaviour` for an id starting `A`, else `decision`; title, slug, name and content exactly per the MigratedNote note (a row's title comes from `topic`, a bullet's from `text`).
- `noteLink` per the note.
- Tests: build `OldEntry` values by hand (the A1 bullet, the A3 rows, the A2 void pair, a text of only `**` and backticks, the Bengali title `বাংলা শিরোনাম`) and compare whole strings. The property case draws titles from `Random(17)` over letters, digits, spaces, backticks, `*`, `-` and `é`, and checks the slug matches `^([a-z0-9]+(_[a-z0-9]+){0,5})?$`.

## Don't

- Don't read or write files; 01-07 does.
- Don't add a `## Decisions` section to the content: the old entries never named one.
