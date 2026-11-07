---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D13
---
# D13 · defaults inside data

A default inside a `data/` file that needs only its own area's `data/` stays (`IoShell`'s process control, `ConfigRepository`'s files). One that crosses areas goes: `ghCommand` grows `files`. *(planner)*
