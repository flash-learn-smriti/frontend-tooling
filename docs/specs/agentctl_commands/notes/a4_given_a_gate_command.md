---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A4
---
# A4 · Given a gate command

Given a gate command, when it runs, then stdout is exactly one JSON line whose
keys are `gate, ok, summary`, then `report` when one was written, then its data keys in
order; it exits 0 when `ok` and 1 otherwise; and it writes
`.agent/runs/<topic>/<report name>.json` (that map without `report`, plus `details`, two-space
indent) only
when `docs/specs/<topic>` exists (`motion-check` in an empty checkout: exit 0, no report;
`plan-check demo` with an empty `docs/specs/demo/`: exit 1, report written).
