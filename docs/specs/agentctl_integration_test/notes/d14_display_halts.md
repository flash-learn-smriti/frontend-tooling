---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D14
---
# D14 · A display that won't start in a gate halts

No agent can fix a missing display, so a gate whose device run throws `DisplayUnavailable` fails with a `display_unavailable` key in its verdict, which halts with no fixer, naming `mise run doctor`. A build failure or a failing case is an ordinary red result. (user: no objection)
