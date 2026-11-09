---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A4
---
# A4 · Copied lines become links

Given a note of spec `t`, old or migrated, has the prose line
`The header holds the mode icon, Preview, Rename and Delete` and a step body has
`  - The header holds the mode icon, Preview, Rename and Delete`, when it migrates, then that line
becomes `  - [[specs/t/notes/<note>|<label>]]`: the label is the note's `# ` heading with ` · `
turned into ` — ` (`A35 — <title>`), else the note's name. Lines in fenced code, headings, lines
under 40 characters and step frontmatter are untouched.

## Decisions

D6.
