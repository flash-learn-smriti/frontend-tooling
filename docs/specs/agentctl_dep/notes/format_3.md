---
tags:
  - spec-note
topic: agentctl_dep
kind: rule
---
# format 3

`format: 3` in plan.md's frontmatter turns on the dependency and version rules; format 2 plans
validate as before.

Where it lives: `format3Issues(plan, planMd:, baselines:, workspacePackages:)` in
`tool/agentctl/lib/src/plan/domain/format3_rules.dart`, called from `planIssues`
(`plan_rules.dart`) when `plan.format >= 3`.

## Facts

- `format3Issues` = `depsShapeIssues` of every step (each issue prefixed `<step path>: `) +
  `stepVersionIssues` + `versionsTableIssues` + `depStateIssues`
  ([[specs/agentctl_dep/notes/deps_declaration|deps declaration]],
  [[specs/agentctl_dep/notes/version_rules|version rules]],
  [[specs/agentctl_dep/notes/versions_table|Versions table]]).
- Format 2: a step whose frontmatter has `version` or `deps` gets
  `<step path>: version: and deps: need format: 3 in plan.md`; nothing else changes.
- Format 3 keeps every format-2 rule (size, files, exemplar, …).
- The old (trusted-root) plan-check accepts format 3 and ignores the new keys, so this feature's
  own plan is format 3 from the start.

## Decisions

D5, D17.
