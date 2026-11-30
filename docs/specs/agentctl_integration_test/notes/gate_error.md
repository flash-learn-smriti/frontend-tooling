---
tags:
  - spec-note
topic: agentctl_integration_test
kind: entity
---
# GateError

agentctl's exception for a run that must stop with a fix the human applies (`GateError(message)`); the runner turns it into exit 2 and prints the message, as `requireTools` does for a missing tool. In this spec: preflight's device-toolchain checks (05-03, [[specs/agentctl_integration_test/notes/a17_preflight|A17]]), the native-asset seed when no checkout holds the [[specs/agentctl_integration_test/notes/sqlite3mc_download|sqlite3mc download]] (05-05), and `agentctl t`'s `device runs happen in the gates: <reason>` (03-08, [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]]).

## Decisions

[[specs/agentctl_integration_test/notes/d8_warm_state|D8]], [[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]], [[specs/agentctl_integration_test/notes/d5_agent_t|D5]]
