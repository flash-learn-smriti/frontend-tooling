---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D7
---
# D7 · the run-chain composition

`orchestrator/entry.dart` moves to `lib/src/core/di/chain_run_root.dart`, already exempt from the construction rule; `run_chain_command.dart` and `feature_run_command.dart` call it there. The `entry.dart` exemption goes once the file is gone (20-02). (user)
