---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D22
---
# D22 · Byte pins

A literal-string test per row shape and per state file (`expect(jsonEncode(x.toJson()), '<literal>')`) is where byte identity is pinned; no test compares raw bytes today. *(planner)*
