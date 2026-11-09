---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A5
---
# A5 · Given the flag

Given the flag, when the worktree's `tool/agentctl/lib` differs from the merge-base, then the gate binary is compiled from the trusted root's sources and its stamp ignores the worktree.
