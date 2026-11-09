---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A7
---
# A7 · Given any writer role

Given any writer role, when it edits `packages/*/pubspec.yaml`,
`*/pubspec_overrides.yaml`, `pubspec.lock` or (under self hosting) `tool/agentctl/pubspec.yaml`,
then `pre_edit.sh` denies it with a message that the dependencies and versions are the plan's
and that an undeclared one is a `test_dispute`; the test-writer's red allowlist has no pubspec.
