---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A2
---
# A2 · placement rejects the legacy spots

Given the paths `lib/src/spec.dart`, `lib/src/commands/run.dart` and
`lib/src/orchestrator/run_chain.dart`, when `placementIssues` runs, then it returns exactly:

- `lib/src/spec.dart: not in core or an area`
- `lib/src/commands: not core or an area`
- `lib/src/orchestrator: not core or an area`

Given `lib/agentctl.dart`, `lib/src/core/failure.dart`, `lib/src/core/di/injection.dart` and
`lib/src/core/layout/layout_rules.dart`, it returns nothing. An unknown folder is still reported
once, now as `lib/src/<folder>: not core or an area`.

## Decisions

D6, D11.
