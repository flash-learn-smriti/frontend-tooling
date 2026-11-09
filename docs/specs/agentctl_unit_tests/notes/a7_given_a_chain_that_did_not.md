---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A7
---
# A7 · Given a chain that did not

Given a chain that did not change `tool/agentctl`, the gate runs no agentctl suite and
reports no agentctl coverage; given an agentctl suite cached from an earlier pass, the gate
reports the coverage stored with it, and re-runs the suite when no lcov was stored.
