---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D25
---
# D25 · Repo carries the environment

`Repo` gets `required Map<String, String> environment` for the `SecretSet.load` it does when built without secrets; tests pass `const {}`, so a developer's `ANTHROPIC_*`/`CLAUDE_*` values no longer reach them. *(planner)*
