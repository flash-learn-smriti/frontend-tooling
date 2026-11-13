---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A3
---
# A3 · Given agentctl run in a git

Given agentctl run in a git checkout, when it gets `nope`, `plan-check` (no topic),
`quick t` (no `--since`), `status nosuch` (no run) or `plan-check nosuch` (no spec), then
stdout is one JSON line with exactly the keys `gate`, `ok` (false) and `error`, the error's
first line is `unknown command "nope"`, `plan-check: missing <topic>`,
`quick: missing --since=<value>`, `no run has written a status yet: <path>` or
`no such spec: docs/specs/nosuch`, and it exits 2.
