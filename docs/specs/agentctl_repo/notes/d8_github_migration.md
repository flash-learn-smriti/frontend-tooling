---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D8
---
# D8 · GitHub migration

Call sites are folded first with a transitional passthrough `orThrow` (in `core/failure_bridge.dart`), the logic moves into native adapters, then the interfaces flip. The passthrough lives in `core/failure_bridge.dart` with the real `orThrow`, so a folded file imports one library either way (plan-critic); `GitHub` and `Board` stay as typedefs of the new interfaces (`ponytail:`) until `agentctl_commands` moves their users. Dart's extension resolution was checked while planning. *(planner)*
