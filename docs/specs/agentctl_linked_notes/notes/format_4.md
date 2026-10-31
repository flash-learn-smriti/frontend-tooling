---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: rule
---
# format 4

`format: 4` in plan.md's frontmatter moves a spec's decisions and acceptance examples into
notes. It keeps every format-3 rule and adds the note rules; format 3 and below are judged
exactly as today.

Where it lives: `format4Issues(ws, plan)` in
`tool/agentctl/lib/src/plan/domain/format4_rules.dart`, called from `planIssues`
(`plan_rules.dart`) when `plan.format >= 4`.

## Facts

- `format4Issues` composes, in this order, the frontmatter rules and the id, link, copy and
  old-form checks of [[specs/agentctl_linked_notes/notes/note_ids|note ids]] and
  [[specs/agentctl_linked_notes/notes/copied_line|copied line]].
- It reads the spec once through `specNotes` and `specBodies`
  ([[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]]).
- Old forms, rejected only at format 4:
  - `<dir>/plan.md: format 4 keeps decisions in notes; D7 is still a Decisions table row`
  - `<dir>/requirements.md: format 4 keeps acceptance examples in notes; A1 is still an inline
    bullet`
  A Decisions row is a line matching the table-row regex `Plan.load` already uses; an inline
  bullet is one `acceptanceLines` would match.
- `plan.format >= 3` keeps gating the dependency and version rules, so a format-4 plan carries
  `version:`, `deps:` and a Versions table as a format-3 one does.
- Today's `plan-check` has no upper bound on `format:`, so a format-4 plan validated by the
  trusted root is simply judged as format 3 until this feature merges.

## Decisions

D1, D2, D8, D9.
