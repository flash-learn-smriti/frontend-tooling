---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D16
---
# D16 · Config

Entities freezed; `parseBudgets`, `parseLadder`, `parseRoles`, `parseForbidGlobal`, `parseAgentctlConfig` are pure functions over the decoded YAML node in `domain/`, returning `Left(Failure.parse('tool/agentctl/config.yaml', reason))` with today's reasons (its `message` is today's `GateError` text); each entity keeps a static `load(ws, {read})` shim until its callers moved; [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] takes the config *file* path (the trusted root's, the worktree's or a gate's `--config`), so `ConfigReader` goes. *(planner)*
