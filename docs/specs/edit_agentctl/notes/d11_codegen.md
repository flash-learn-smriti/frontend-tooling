---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D11
---
# D11 · Codegen

Under the flag, when `tool/agentctl/pubspec.yaml` lists `build_runner` and this phase's pending changes touch `tool/agentctl`, the orchestrator runs `dart run build_runner build -d` there through the tooling snapshot's `run.sh` (gate sandbox, offline; `agentctl deps` already resolved outside) before the phase commit (A16, A17). A non-zero exit is logged and the next gate judges the tree *(planner)*. Changed after the plan-critic showed unsandboxed codegen runs agent-controlled code (package config, cached build script, build hooks).
