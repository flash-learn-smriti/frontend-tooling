---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: entity
---
# LinkedNote

One parsed `docs/specs/<topic>/notes/<name>.md`: its path and name, the frontmatter values
`plan-check` judges, and the body every brief inlines.

Where it lives: `LinkedNote` in `tool/agentctl/lib/src/plan/domain/entities/linked_note.dart`,
loaded by `specNotes` in `lib/src/plan/domain/spec_notes.dart`.

## Facts

- Fields: `path` (workspace-relative), `name` (the file name without `.md`), `body`, `topic`,
  `kind`, `id`, `specNote`. `topic`, `kind` and `id` are null when the frontmatter has no such
  key; `specNote` is true only when `tags:` holds `spec-note`, written as a flow or a block list.
- `body` is the file with its leading frontmatter removed and trimmed — the same text
  `linkedNotesSection` already inlines.
- `specNotes(ws, plan)` returns every `*.md` directly under `<plan.dir>/notes/`, in path order,
  and nothing for a spec with no such folder.
- `specBodies(ws, plan)` is the spec's prose by path: `requirements.md` and `plan.md` with their
  frontmatter stripped, plus each step's `body`. A missing file is absent from the map. The
  note rules and the identifier rule read the spec through it.
- A freezed entity, so its part file comes from
  `dart run tool/agentctl/bin/gen.dart tool/agentctl`.

## Decisions

D3, D4, D14.
