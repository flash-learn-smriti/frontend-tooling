---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# AgentctlConfig

`tool/agentctl/config.yaml`, committed, loaded by `AgentctlConfig.load(Workspace ws)` in `tool/agentctl/lib/src/config.dart`. Missing file → `null` (tests and forks without a board skip every board write); a present file with a missing key → `GateError` naming the key.

```yaml
board:
  owner: Shakleen
  number: 8
  fields: {status: Status, priority: Priority, size: Size, estimate: Estimate, start: Start date, target: Target date}
  statuses: {backlog: Backlog, draft: Draft, ready: Ready, in_progress: In progress, in_review: In review, done: Done}
steps_per_day: 10
```

Used by [[specs/orchestrator_v3/notes/board|Board]] and [[specs/orchestrator_v3/notes/estimates|estimates]].
