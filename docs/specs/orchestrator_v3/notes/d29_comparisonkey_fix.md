---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D29
---
# D29 · comparisonKey fix

`comparisonKey('a. .')` is `'a.'` but `comparisonKey('a.')` is `'a'` — not idempotent. The trailing pattern becomes `[.,;:!?।\s]+$` so trailing punctuation and spaces strip together (A36, A51). *(planner — found while planning; audit)*
