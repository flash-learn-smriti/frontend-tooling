---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D2
---
# D2 · The display starts in the gate process, on demand

The [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] is started by agentctl's own code, inside whatever sandbox it runs in, only around a [[specs/agentctl_integration_test/notes/device_run|device run]] (a planned integration file or a `-d linux` verify command), and stopped right after. `run.sh` doesn't start Xvfb. Gates without device runs never need Xvfb. (user)
