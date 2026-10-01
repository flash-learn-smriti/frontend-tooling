---
tags:
  - spec-note
topic: orchestrator_v3
kind: rule
---
# Estimates

Formulas every estimate step uses. `steps_per_day` comes from [[specs/orchestrator_v3/notes/agentctl_config|AgentctlConfig]] (10: a Claude **Pro** subscription's pace).

- **Size** from the upper step bound: XS ≤ 5, S ≤ 10, M ≤ 20, L ≤ 40, XL > 40.
- **Days** = ⌈upper ÷ `steps_per_day`⌉ (milestone) or ⌈planned steps ÷ `steps_per_day`⌉ (plan).
- **Schedule** (milestone): features in topological order of `depends_on`, ties by priority (P0 first) then note order; one after another, calendar days, inclusive: a 3-day feature starting 10-01 ends 10-03, the next starts 10-04. Milestone due date = the latest target.
- **Planned** (`publish-plan`): `planned_steps` = step files with `runner: agent` (human steps have no measured actuals), `planned_days`; board Estimate = `planned_days`, Target date = Start date (or today if empty) + `planned_days` − 1.
- **Actual** (wrap-up that moves the card to In review): start = the earliest commit carrying `Agent-Topic: <topic>` and `Agent-Phase: start` (any chain), end = injected `now`; `actual_days` = hours ÷ 24 rounded to 0.1; `steps_per_day_actual` = `planned_steps` ÷ `actual_days` rounded to 0.1. Hand-run chains have no start commit, so they don't count.
- **Tracked** in requirements.md frontmatter: `estimate_steps`, `estimate_days` (feature-start), `planned_steps`, `planned_days` (publish-plan), `actual_days`, `steps_per_day_actual` (wrap-up). `docs/bases/estimates.base` lists them.
- **Report**: an issue comment with estimated / planned / actual steps and days, scope drift (planned − estimated steps) and speed drift (planned − actual days; positive = ahead).
- **Calibration**: `agentctl estimates` prints the median `steps_per_day_actual` over finished features; with ≥ 3 it recommends it over the configured value.
