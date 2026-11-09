---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A6
---
# A6 · Given a GateResult('g'

Given a `GateResult('g', ok: true, summary: 's', data: {'b': 1, 'a': 2})`, when
`toJson(report: 'r')` runs, then the keys are `gate, ok, summary, report, b, a`; without
`report` there is no `report` key; `details` never appears in `toJson`; `writeReport` writes
`JsonEncoder.withIndent('  ')` of `{...toJson(report: null), 'details': details}` to
`.agent/runs/<topic>/<name>.json` and returns that relative path; polish-verify's
`failing_tests` and `dependent_errors` follow `diagnostics, boundary_violations` and
`regressions`.
