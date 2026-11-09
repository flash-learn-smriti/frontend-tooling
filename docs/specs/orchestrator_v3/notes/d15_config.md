---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D15
---
# D15 · Config

`tool/agentctl/config.yaml` holds the board (owner, number, field and status names) and `steps_per_day: 10`. No file → no board writes. See [[specs/orchestrator_v3/notes/agentctl_config|config]]. *(planner: file location and shape)*
