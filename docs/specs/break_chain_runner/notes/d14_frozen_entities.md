---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D14
---
# D14 · Frozen entities

`Finding`, `ReviewState` hand-write JSON (`@Freezed(fromJson: false, toJson: false)`), byte for byte; a running review holds its state in a mutable `ReviewBook`; a finding read after an update is the returned copy. `LadderResult` freezed, no JSON. *(planner)*
