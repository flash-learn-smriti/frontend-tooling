---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D12
---
# D12 · Test runner

`flutter_tests.dart` picks `dart test` for a package whose pubspec has no `sdk: flutter` dependency, `flutter test` otherwise; same JSON reporter and `--timeout` (A18). *(planner: by SDK, not by path)*
