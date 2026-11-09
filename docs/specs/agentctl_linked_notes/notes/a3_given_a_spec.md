---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A3
---
# A3 · Given a spec

Given a spec, when its bodies are collected, then `requirements.md` and `plan.md`
appear under their paths with their frontmatter stripped, and every step under its path with
its body; a missing `requirements.md` or `plan.md` is left out.
