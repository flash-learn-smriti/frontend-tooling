---
tags:
  - spec-note
topic: agentctl_finish
kind: entity
---
# MigratedNote

The note file one [[specs/agentctl_finish/notes/old_entry|OldEntry]] becomes.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/migrated_note.dart`, freezed:
`MigratedNote({required OldEntry entry, required String name, required String title, required String content})`;
built by `migratedNote(String topic, OldEntry entry)` in `lib/src/plan/domain/migrated_notes.dart`.

- **Title** — strip markdown from the bullet's text or the row's topic: `[[a|b]]` → `b`, `[[a]]` → `a`,
  drop `**`, `*`, `~~` and backticks, then the characters `|`, `[`, `]`, `#`, `^`. A bullet's title is
  cut at its first comma; both are split into words on any whitespace (newlines included), cut to
  their first six words joined by one space, and lose trailing `.,;:!?` and spaces. When the
  stripped title has no letter or digit (`[\p{L}\p{N}]`), the title is the id.
- **Slug** — computed from the stripped title before that fallback: lower-cased, every run outside `[a-z0-9]` turned into `_`, `_` trimmed, its
  first six `_` parts kept. So a markup-only title and a Bengali title both name the file `a5`.
- **Name** — the lower-cased id, then `_<slug>` when the slug is not empty: `a1_given_a_deck`.
- **Content** — frontmatter `tags:` (`  - spec-note`), `topic: <topic>`, `kind: behaviour` or
  `decision`, `id: <id>` in that order, then `# <id> · <title>`, a blank line, the entry's text, and
  one trailing newline.
- **Link** — `noteLink(String topic, MigratedNote note)`:
  `[[specs/<topic>/notes/<name>|<id> — <title>]]`.

## Decisions

D8, D17.
