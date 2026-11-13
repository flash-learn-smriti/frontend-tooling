---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A1
---
# A1 · Given an lcov report whose tool/agentctl/lib

Given an lcov report whose `tool/agentctl/lib` files have 8 of 10 executable lines hit,
a generated `lib/src/x.g.dart` with 0 of 5 and a `test/` file with 0 of 3, when the line
coverage of `tool/agentctl` is computed, then it is 8 hit of 10 executable, with `SF:` paths
absolute (`/home/…/tool/agentctl/lib/a.dart`) or package-relative (`lib/a.dart`) counted alike.
