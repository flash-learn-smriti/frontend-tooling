---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D17
---
# D17 · Git reach

`out` and `run` are the raw escape hatch (`ponytail:`); the raw `ws.git` calls in `gate_cache`, `spec`, `trusted_root`, `native_assets`, `deps`, `docs_check`, `entry` and `Workspace.discover` stay, for `agentctl_commands`. *(planner)*
