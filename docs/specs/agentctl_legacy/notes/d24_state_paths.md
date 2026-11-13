---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D24
---
# D24 · state paths take their environment

`StatePaths.forTopic`, `history`, `sdkManifest`, `machineLock` and `resolveFlutterSdk` take `required HostEnvironment host`, and `forTopic` and `resolveFlutterSdk` `required FileStore files` — added nullable in 04-07 (with today's fallbacks), passed by every caller in 05–06, required in 06-06; `featureFinish` and `rollback` take the `StatePaths` their command builds. *(planner)*
