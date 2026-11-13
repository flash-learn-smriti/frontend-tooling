---
tags:
  - spec-note
topic: break_chain_runner
kind: behaviour
id: A5
---
# A5 · Given the run scope built with

Given the run scope built with the test fakes, when `getAll<Phase>()` is read and
sorted by `order`, then it yields red, green, snap, polish, check with orders 10, 20, 30,
40, 50; a `strict` step with goldens runs all five in that order, a `refactor` step skips
red, a `characterize` step skips green, a step without goldens skips snap.
