---
tags:
  - spec-note
topic: agentctl_finish
kind: entity
---
# NoteMigration

What migrating one spec would write, computed before anything is written.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/note_migration.dart`, freezed:
`NoteMigration({required Map<String, String> writes, required List<String> conflicts})`; built by
`noteMigration(Workspace ws, Plan plan)` in `lib/src/plan/domain/note_migration.dart`.

- `writes` — repository-relative path → new full text, only for files whose text would change
  (a new note whose file already holds the same content is left out).
- `conflicts` — one message per refusal, in path order:
  `<note path>: already declares <id>` for an existing note, at a path other than its entry's
  target, whose `id` is a migrated id, and
  `<note path>: exists with other content` for a target file that differs.
- A plan already at `format: 4` yields no writes and no conflicts.

## Decisions

D9, D10.
