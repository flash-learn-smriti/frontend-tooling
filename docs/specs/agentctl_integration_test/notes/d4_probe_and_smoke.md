---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D4
---
# D4 · A human probe first, a real smoke last

Agent tests only see fake shells. Human chain 01 opens with a manual probe that runs a scratch app in bubblewrap with Xvfb exactly as the gate will, and records the result in [[specs/agentctl_integration_test/notes/probe_findings|probe findings]]; human chain 06 closes with a real `agentctl t` run through `run.sh` (A20). When the probe contradicts a note, the planner re-plans chains 03–05 before they run. (user)
