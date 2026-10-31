---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: term
---
# behaviour note

A spec note with `kind: behaviour` and `id: A<n>`: one acceptance example, held in its own file
instead of a bullet of requirements.md.

Where it lives: `docs/specs/<topic>/notes/a<n>_<slug>.md`, from the template
`docs/_templates/spec_behaviour.md`.

## Facts

- The file name starts with the lowercased id and an underscore (`a3_dangling_link.md`); the id
  itself is resolved from the frontmatter, never from the name.
- `requirements.md`'s `## Acceptance examples` lists one link per note, alias first the id:
  `- [[specs/<topic>/notes/a3_dangling_link|A3 — a dangling link]]`. Every behaviour note must
  be linked from there.
- A step cites it as today, `(A3)` in a test case name, and the brief inlines the note's whole
  body where the acceptance bullets used to go.
- The body is free prose: a Given/When/Then over as many lines or paragraphs as it needs.

## Decisions

D5, D6, D12.
