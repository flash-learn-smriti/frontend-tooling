---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A11
---
# A11 · Given tool/agentctl/config.yaml as committed

Given `tool/agentctl/config.yaml` as committed, when the config repository
loads it, then the values equal today's; given each malformed shape `config_test.dart`
covers, then the `Failure.parse` message folded by `orThrow` equals today's `GateError`
text word for word; given no file, then the board is null and the rest are defaults.
