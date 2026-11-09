---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A10
---
# A10 · Given a format-3 plan

Given a format-3 plan, when `plan-check` reads `deps:`, then it rejects
`foo:{path: ../foo}`, a git or hosted source, `override:foo:1.0.0`, `Foo`, `flutter_test`,
`collection` (no constraint), `collection:any`, `design:^7.0.0` (a workspace package with a
constraint), a key other than `add:`/`remove:` and a `remove:` entry with a constraint, and
accepts `collection:^1.19.0`, `dev:mocktail:^1.0.0`, `design` and `dev:fuzz_support`.
