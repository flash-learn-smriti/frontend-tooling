---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D6
---
# D6 · Gates stay sandboxed

The chain still runs every gate as `[agentctlBin, …argv]` inside `run.sh`; "through one interface" is the typed `GateCall` the phases build and the gate commands parse. (user: no objection)
