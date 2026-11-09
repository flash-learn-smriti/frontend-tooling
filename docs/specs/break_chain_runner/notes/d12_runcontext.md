---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D12
---
# D12 · RunContext

Freezed: the constructor's per-run values, `started`, the nullable `board`, `supervisor`, `root`, `gateOverride` (GetIt cannot register null) and the `resolveDependencies` / `checkSdk` test hooks; `typedef Log` moves into it. *(planner)*
