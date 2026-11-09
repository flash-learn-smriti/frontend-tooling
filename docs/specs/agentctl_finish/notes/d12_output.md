---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D12
---
# D12 · Output

[[specs/agentctl_finish/notes/migrate_notes|migrate-notes]] prints one JSON line as every gate command does, with `changed`, `issues` and `other_issues` under its data; `just migrate-notes TOPIC=<t>` pretty-prints it through `jq` like `just docs-check`. (user: no objection)
