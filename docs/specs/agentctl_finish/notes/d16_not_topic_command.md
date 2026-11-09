---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D16
---
# D16 · Not a trusted-root command

`migrate-notes` is not added to `_topicCommands` in `lib/agentctl.dart`: it reads only the checkout's own `docs/specs/<topic>/` and `config.yaml`, like `plan-check`. *(planner)*
