---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D8
---
# D8 · pub add

One `pub add` call per package with every descriptor (`dev:` passed through) instead of a separate `--dev` call; a bare workspace name is passed as `name:any`; removals run before adds. (user: no objection)
