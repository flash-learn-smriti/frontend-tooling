---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A16
---
# A16 · Given a format-4 step that both

Given a format-4 step that both cites `A3` and links `[[specs/topic/notes/a3_x]]`,
when a brief is built, then the note's body appears once, the Linked notes section does not
repeat it, and the note's path appears once in the brief's `inlined` list.
