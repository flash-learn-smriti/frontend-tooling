---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D28
---
# D28 · Phase lists

`pr_body.dart`, `github_reporter.dart` and `gate_override.dart` keep their phase lists; `deps` is unoverridable because `_allowed` already excludes it. *(planner)*
