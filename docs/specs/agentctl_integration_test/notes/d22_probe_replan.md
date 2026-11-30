---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D22
---
# D22 · How the probe re-plan reshaped the chains

The socket dir, the EGL pin and the dir failure push 03-02 past six cases, so `XvfbDisplay.stop` and the `DeviceRuns.none` case move to a new 03-03 (old 03-03…03-08 become 03-04…03-09); 03-02 leaves `stop` as a no-op that 03-03 makes real. The exact-hash seed ([[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]]) is a new 05-05 at the end of chain 05, independent of 05-03, which already calls `seedNativeAssets`. Versions are unchanged: both land in chains that already go minor. *(planner)*

## Decisions

[[specs/agentctl_integration_test/notes/d15_chains|D15]]
