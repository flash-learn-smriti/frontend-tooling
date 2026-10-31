---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: term
---
# decision note

A spec note with `kind: decision` and `id: D<n>`: one settled decision, held in its own file
instead of a row of plan.md's Decisions table.

Where it lives: `docs/specs/<topic>/notes/d<n>_<slug>.md`, from the template
`docs/_templates/spec_decision.md`.

## Facts

- The file name starts with the lowercased id and an underscore (`d2_rollout.md`); the id is
  resolved from the frontmatter.
- `plan.md`'s `## Decisions` lists one link per note, alias first the id:
  `- [[specs/<topic>/notes/d2_rollout|D2 — rollout]]`. Every decision note must be linked from
  there.
- The H1 is `# D2 · <topic of the decision>`; the body is the decision, ending with who settled
  it — `(user)`, `(user: no objection)` or `*(planner)*` — exactly as a table row does today.
- A step names it in `decisions:` as today, and the brief inlines the note's body where the
  table rows used to go.

## Decisions

D5, D7, D12.
