---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A13
---
# A13 · Given chain 01 on demo

Given chain 01 on `demo`, then a first step without `version:` is rejected, a later
step of the chain that sets one is rejected, `0.2` is malformed and `0.1.0 → 0.3.0` skips a step;
`0.1.1`, `0.2.0` and `1.0.0` are accepted; chain 02 is measured from chain 01's version.
