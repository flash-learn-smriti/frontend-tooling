---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D10
---
# D10 · Migration

Until chain 07, `ChainRun` keeps its constructor and builds each collaborator in a `late final` field; moved bodies stay textually the same but for collaborator prefixes, dropped underscores and `RunAccess` names; no delegate is left behind except D7's forwards. 07-02 adds the injected constructor and keeps the hand wiring in `ChainRun.standalone`, which 07-03 deletes. (user: no objection)
