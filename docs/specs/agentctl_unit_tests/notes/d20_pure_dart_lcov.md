---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D20
---
# D20 · Pure-Dart lcov

`runPackageTests(…, coverage: true)` on a package without the Flutter SDK passes `--coverage-path=coverage/lcov.info`, so the chain gate's diff coverage counts pure-Dart packages under `packages/` too, and the `ponytail:` in `flutter_tests.dart` goes (A3). *(planner)*
