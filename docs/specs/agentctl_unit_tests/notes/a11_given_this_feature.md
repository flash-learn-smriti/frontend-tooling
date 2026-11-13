---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A11
---
# A11 · Given this feature

Given this feature, whose own chains run the trusted root without the new gate code,
when each chain PR is reviewed, then the human runs `just agentctl-coverage` on the chain branch
and compares it with 88.7 − 0.5 ([[specs/agentctl_unit_tests/notes/human_chain|human chain]]).
