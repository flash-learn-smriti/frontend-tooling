---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A15
---
# A15 · Given plan.md's Versions table with a

Given plan.md's `## Versions` table with a row `| demo | 0.1.0 | 0.2.0 | 01-01 |`,
then `plan-check` rejects a step version with no row, a row with no step, a row whose `To`
differs from its step's `version:`, a `From` that isn't the previous row's `To` (the baseline
for a package's first row), and a step version with no table at all.
