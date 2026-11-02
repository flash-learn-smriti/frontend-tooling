---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D5
---
# D5 · counting changed lines

`changedLines` counts lines added plus lines removed in an LCS line diff, summed over the edited files, against the requirement's 40. It is a constant (`amendLineLimit`), not configuration. *(planner)* (user: no objection)
