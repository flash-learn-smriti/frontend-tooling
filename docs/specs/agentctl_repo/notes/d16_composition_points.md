---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D16
---
# D16 · Composition points

`lib/agentctl.dart` and `lib/src/orchestrator/entry.dart` may construct; stateless system adapters (`SystemClock`, `IoProcessControl`) may be `const` default parameters of legacy classes until `agentctl_commands`. *(planner)*
