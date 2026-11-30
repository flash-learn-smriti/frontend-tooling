---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A17
---
# A17 · Preflight warms and checks a device chain

Given chain 04 has a step with a test file under `integration_test/`, when preflight runs, then it seeds native assets from the main checkout (`seedNativeAssets`) and stops with a `GateError` (exit 2, as `requireTools` does) naming the fix when `Xvfb` is in none of the gate sandbox's `PATH` directories (`/usr/local/bin`, `/usr/bin`, `/bin`) (`install Xvfb: mise run setup:system`) or `<sdk>/bin/cache/artifacts/engine/linux-x64` is missing (`flutter precache --linux`). Given a chain with no such step, it checks neither and seeds nothing extra.

## Decisions

[[specs/agentctl_integration_test/notes/d8_warm_state|D8]]
