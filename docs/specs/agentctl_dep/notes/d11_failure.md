---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D11
---
# D11 · Failure

A failing pub call puts the pubspecs and `pubspec.lock` back as they were and halts at `<id> deps` with pub's last 15 lines; an outage-looking output is retried by `InfraRetry` first; the halt is not overridable. (user: no objection)
