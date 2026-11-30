---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A8
---
# A8 · Characterize ignores test-side helpers

Given a `characterize` step on `smriti` whose planned integration cases all pass and which added `apps/smriti/integration_test/harness/harness.dart` and `apps/smriti/test/harness/fake_backend.dart`, when red runs, then it passes: neither file is a `lib/` change. Given the same step also changed `apps/smriti/lib/main.dart`, then red fails with `characterize: lib file(s) changed`.

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]]
