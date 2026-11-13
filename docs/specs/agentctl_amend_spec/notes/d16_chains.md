---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D16
---
# D16 · chains and versions

Eight chains. The gate fixes land first, so the wiring after them runs on gates that judge it right: 01 the check gate's scope, 02 budgets and gates, 03 the review split. Then 04 the pure amendment rules, 05 the amender, 06 the green-phase wiring, 07 the gate disputes, and 08 the docs (human, last). One `tool/agentctl` version per chain: a minor for each agent chain, then a patch. The trusted root runs `dev`'s agentctl, so none of these fixes helps this feature's own run before it merges. (user: the scope; planner: the order)
