---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A3
---
# A3 · Given a package without the Flutter

Given a package without the Flutter SDK, when the chain gate tests it with coverage,
then it runs `dart test --reporter json --coverage-path=coverage/lcov.info` in that package and
that `coverage/lcov.info` feeds diff coverage; a Flutter package still runs
`flutter test --no-pub --reporter json --coverage`.
