---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A4
---
# A4 · Given a document whose frontmatter holds

Given a document whose frontmatter holds `coverage_floor: 88.7`, when the number is read,
then it is 88.7; an absent key, a quoted value, a word, or a key only in the body reads as none.
