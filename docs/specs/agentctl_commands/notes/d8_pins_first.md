---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D8
---
# D8 · Pins first

Chain 01 pins the CLI by running the binary in a temporary git checkout (01-02, 01-03) and `GateResult`'s JSON (01-04) and polish-verify's key order (01-05) before anything changes. (user: no objection)
