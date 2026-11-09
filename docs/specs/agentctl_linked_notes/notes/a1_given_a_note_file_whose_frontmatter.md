---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A1
---
# A1 · Given a note file whose frontmatter

Given a note file whose frontmatter holds `tags: [spec-note]` (flow or block),
`topic: topic`, `kind: decision` and `id: D2`, when the spec's notes are loaded, then the note
carries those four values and a body with the frontmatter stripped and trimmed; an absent key
reads as null.
