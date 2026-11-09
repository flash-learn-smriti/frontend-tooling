---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D12
---
# D12 · check

`check` halts (no fixer, no override) on a `pubspec.yaml` or `pubspec_overrides.yaml` in the agents' diff; deps and human commits are left out; `pubspec.lock` is not judged, since the orchestrator's own `pub get` rewrites it and the pre-edit hook denies it to agents. (user: no objection)
