---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D14
---
# D14 · signature changes stay additive

A parameter whose callers do not fit one step is added nullable first (unused, or with today's fallback), the callers migrate a step at a time, then it goes required ([[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]]). *(planner)*
