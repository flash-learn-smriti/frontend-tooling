---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# GateError

agentctl's "stop with a message" exception: `class GateError implements Exception` in `tool/agentctl/lib/src/result.dart`.

- Thrown by preflight and lifecycle commands for conditions a human must fix (not ready, wrong branch, missing config key). `lib/agentctl.dart` turns an escaped `GateError` into exit code 2 with its message.
- A `Halt` (in `orchestrator/repo.dart`) is different: raised mid-run, it posts a halt report on the chain PR and labels it `agent:halted`.
- This feature throws it from `stackBase`, `restack`, `ChainRun.preflight` (human chain), `AgentctlConfig.load`, `Board.ensureReady`, `MilestoneNote.parse` and `publishMilestone`. Messages always say what to do next.
