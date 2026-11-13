---
id: 01-07
title: Compute a spec's migration
packages: [tool/agentctl]
tdd: strict
decisions: [D9, D10]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/note_migration.dart
  - tool/agentctl/lib/src/plan/domain/note_migration.dart
stubs: |
  // entities/note_migration.dart — freezed, exactly as the NoteMigration note shows, with its generated part.
  // note_migration.dart
  NoteMigration noteMigration(Workspace ws, Plan plan) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_migration_test.dart
    cases:
      - "writes a behaviour and a decision note and rewrites requirements.md and plan.md of an old spec (A1, A3)"
      - "links a step body's copied line and keeps the step's frontmatter byte for byte (A4)"
      - "has no writes for its own applied result, nor for a format-4 spec (A6)"
      - "leaves out a target note that already holds the same content (A7)"
      - "reports a conflict for an existing note declaring a migrated id and for a target file with other content (A7)"
      - "over 30 seeded random old specs format4Issues of the applied result is empty (A10)"
exemplar: tool/agentctl/test/plan/domain/spec_notes_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/note_migration_test.dart"
forbid: ['\bprint\(', '\bdart:io\b', '\bws\.write\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): compute a spec's note migration"
---
# 01-07 · Note migration

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/note_migration|NoteMigration]] · [[specs/agentctl_finish/notes/migrated_note|MigratedNote]] · [[specs/agentctl_finish/notes/copied_line|copied line]] · [[specs/agentctl_finish/notes/note_rules|note rules]].

## Goal

`noteMigration` reads one spec and returns every file migrating it would write, or the conflicts that refuse it (A1, A3, A4, A6, A7).

## Do

- Create the freezed `NoteMigration` as its note shows, in `lib/src/plan/domain/entities/note_migration.dart`.
- `noteMigration(ws, plan)`: an empty migration when `plan.format >= 4`. Else read `plan.requirements` and `${plan.dir}/plan.md` and build notes with `oldExamples`, `oldDecisions` and `migratedNote(plan.topic, …)`, each at `${plan.dir}/notes/<name>.md`.
- Conflicts, checked against `specNotes(ws, plan)` and the files, with the NoteMigration messages: an existing note, at a path other than its entry's target, whose `id` is a migrated id; a target path that exists with other content. With any conflict, return them and no writes.
- Rewrite with `migratedRequirements` and `migratedPlan`, then `linkCopiedLines` over the old notes plus `LinkedNote.parse` of each new note: on the two rewritten docs' bodies and each step file's body (`plan.chains` → `step.path`), keeping each file's frontmatter verbatim: for a step, `raw.substring(0, raw.length - step.body.length)` with `step.body` the parsed remainder, so a step without copies round-trips byte for byte and is not in `writes`.
- `writes`: every new note, the two docs and each step whose new text differs from what is on disk.
- Tests: an in-memory `Workspace('/w', RecordingShell(), files: MemoryFileStore())` with files under `docs/specs/topic/`, loaded through `Plan.load(ws, 'topic')`; apply `writes` with `ws.write` in the test for the second run. The property case builds specs from `Random(23)` (1–5 bullets, 1–5 rows, one step whose `decisions:` names a row id and whose body cites a bullet id) and expects `format4Issues` of the applied result to be empty.

## Don't

- Don't write any file: the gate function (01-08) applies `writes`.
- Don't ask GitHub or run `plan-check` here.
