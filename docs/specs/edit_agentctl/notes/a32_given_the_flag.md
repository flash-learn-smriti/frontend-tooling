---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A32
---
# A32 · Given the flag

Given the flag, when a phase commit is written, then its message comes from the trusted root's `templates/commit.md`, so an agent's edit to that template cannot change the commit's trailers.
