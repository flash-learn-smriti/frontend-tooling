---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A4
---
# A4 · Given a step with neither deps

Given a step with neither `deps:` nor `version:`, when the chain runs, then there is no
deps phase and no deps commit, and the next unit is its red (or green) as today.
