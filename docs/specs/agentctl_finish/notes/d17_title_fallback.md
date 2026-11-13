---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D17
---
# D17 · Title fallback

A stripped title with no letter or digit (e.g. only markup) is the id itself; the slug comes from the stripped title before that fallback, so it is empty there and for a Bengali title, and the file is named by the id alone, `a5.md`. `plan-check` reads the id from the frontmatter, never the name. *(planner)*
