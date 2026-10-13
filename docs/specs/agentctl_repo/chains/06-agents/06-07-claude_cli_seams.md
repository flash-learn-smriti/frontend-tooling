---
id: 06-07
title: "ClaudeCli gets a Clock and ProcessControl"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D15, D16]
read: []
files:
  - tool/agentctl/lib/src/agents/data/claude_cli.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart test/probe_context_test.dart test/supervision_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(', '(?<![.\w])killGroup\(']
commit: "refactor(agentctl): ClaudeCli gets a Clock and ProcessControl"
---
# 06-07 · ClaudeCli gets a Clock and ProcessControl

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/claude_cli|ClaudeCli]] · [[specs/agentctl_repo/notes/clock|Clock]] · [[specs/agentctl_repo/notes/process_control|ProcessControl]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The watchdog reads [[specs/agentctl_repo/notes/clock|Clock]] and kills through [[specs/agentctl_repo/notes/process_control|ProcessControl]].

## Do

- `ClaudeCli` takes `required Clock clock` and `required ProcessControl control`; `DateTime.now()` becomes `clock.now()` and `killGroup(...)` becomes `control.killGroup(...)`.
- `entry.dart` and `lib/agentctl.dart` pass `const SystemClock()` and `const IoProcessControl(SystemClock())`; tests constructing `ClaudeCli` pass the same or fakes (setup only).
- The `Timer.periodic` watchdog stays a real timer; `test/supervision_test.dart` passes `const SystemClock()` (a `FakeClock` never trips the idle watchdog).

## Don't

- Don't change the limits, the log lines or the outcome of a killed run.
- Don't delete the top-level `killGroup` forwarder in `supervisor.dart` (07-08).
