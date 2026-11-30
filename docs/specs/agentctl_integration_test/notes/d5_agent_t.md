---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D5
---
# D5 · agentctl t tries the display, then fails clearly

`agentctl t` on an integration file uses the same display. The Claude agent sandbox blocks Unix sockets, so there it will most likely throw `DisplayUnavailable`; `t` then exits non-zero with `device runs happen in the gates: <reason>`, and the test-writer, implementer and fixer prompts say to finish and let the gate run it. Inside the gate sandbox the same command runs the file. (user)
