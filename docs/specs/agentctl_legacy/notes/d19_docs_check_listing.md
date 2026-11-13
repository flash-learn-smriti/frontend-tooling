---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D19
---
# D19 · docs-check lists with -z

`docs_check` lists files through `listFiles`, which passes `-z`; today's newline split saw quoted names for non-ASCII paths, and the repository has none, so the result is the same. *(planner)*
