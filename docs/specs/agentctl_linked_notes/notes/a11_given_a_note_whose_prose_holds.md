---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A11
---
# A11 · Given a note whose prose holds

Given a note whose prose holds a line of 40 characters or more, when that line
appears verbatim in `requirements.md`, `plan.md` or a step body, then `plan-check` reports it
naming the file and the note; a line of 39 characters, one inside a fenced block on either
side, one in frontmatter, the note's `#` heading, or a line holding only a wikilink is not
reported, and a copy differing only in leading, trailing or repeated inner whitespace is.
