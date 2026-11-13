---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A8
---
# A8 · Given a chain gate red on

Given a chain gate red on `agentctl_coverage`, when the fixer is briefed, then the brief
says tool/agentctl's line coverage fell below its floor, to add unit tests for the code the
chain added or left untested, and never to lower `coverage_floor`.
