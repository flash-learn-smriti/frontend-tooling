---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D10
---
# D10 · All or nothing

Every edit is computed in memory first ([[specs/agentctl_finish/notes/note_migration|NoteMigration]]); any conflict refuses the run before one file is written. Git is the undo: there is no `--dry-run`. (user: no objection)
