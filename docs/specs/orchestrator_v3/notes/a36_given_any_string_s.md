---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A36
---
# A36 · Given any string s

Given any string `s`, each `core` sanitizer and `comparisonKey` is idempotent: `f(f(s)) == f(s)`.
