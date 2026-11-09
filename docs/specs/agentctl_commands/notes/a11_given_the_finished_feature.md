---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A11
---
# A11 · Given the finished feature

Given the finished feature, when `test/structure_test.dart` runs, then no
hand-written `lib/` file is over 400 lines, `lineCapAllowlist` does not exist,
`commands/orchestrator_gates.dart`, `commands/plan_check.dart`, `orchestrator/briefs.dart`
and `orchestrator/feature.dart` do not exist, `lib/agentctl.dart` has no `switch`, and the
placement and import rules pass with the `feature` area.
