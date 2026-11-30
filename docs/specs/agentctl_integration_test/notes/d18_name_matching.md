---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D18
---
# D18 · Cases are matched by name from the json reporter

Red, green and check run a whole integration file with `--reporter json` and match planned cases by name exactly as for `test/` (`TestOutcome.matches`); no `--plain-name` selection. (user: no objection)
