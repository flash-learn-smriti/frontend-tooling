---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D28
---
# D28 · Codegen deliverables

A step that adds a freezed class lists its generated freezed part file as a deliverable in **Do**, and any `export` line that keeps old importers compiling; the implementer runs `agentctl gen tool/agentctl` and commits the output. Every freezed class with a hand-written `toJson`/`fromJson` (`LedgerRow`, `InProgress`, `HaltRecord`, `StatusRecord`, `LockRecord`) is annotated `@Freezed(fromJson: false, toJson: false)`. *(planner, plan-critic)*
