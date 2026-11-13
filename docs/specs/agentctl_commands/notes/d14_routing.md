---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D14
---
# D14 · Routing

From 07-02 the runner takes every command it knows and the `switch` the rest; command steps never edit `agentctl.dart`, so a migrated case is unreachable until 08-06 deletes the `switch` (and `agentctl.dart` drops under the cap in that one step). *(planner)*
