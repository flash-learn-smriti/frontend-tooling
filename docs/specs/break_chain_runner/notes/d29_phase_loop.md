---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D29
---
# D29 · Phase loop

`StepPipeline.run` is today's `runStep` made generic: skip a phase that doesn't apply or is done, else `run(s, gateFirst: human)` then `human = false`; snap and check ignore `gateFirst`, check is never done. *(planner)*
