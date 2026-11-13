---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D29
---
# D29 · Flag at run time

Every run reads the flag from `HEAD`'s requirements.md (`selfHostingAtHead`), as the launcher does. `AGENT_TRUSTED_ROOT` set and the flag on must agree, else `GateError`; a root at an older merge-base exits 75 so the launcher moves it (A7). *(planner, plan-critic)*
