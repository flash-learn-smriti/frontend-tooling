---
tags:
  - spec-note
topic: agentctl_dep
kind: term
---
# Versions table

plan.md's record of every planned version, under a `## Versions` heading:

```markdown
## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| demo | 0.1.0 | 0.2.0 | 01-01 |
| demo | 0.2.0 | 0.3.0 | 02-01 |
```

Where it lives: `versionRows(planMd)` and `versionsTableIssues(plan, planMd, baselines)` in
`tool/agentctl/lib/src/plan/domain/versions_table.dart`.

## Facts

- `versionRows` reads the `## Versions` section (`markdownSection` of `spec_text.dart`): every
  `|` line except the header (first cell `Package`) and the `---` separator; cells are trimmed
  and stripped of backticks. Null when there is no such heading.
- Rows per package are taken in plan order of their `Step`; the first row's `From` must equal
  the package's baseline version (skipped when it has none), each later row's `From` the row
  before's `To`.

## Messages (prefixed with `<plan dir>/plan.md: `)

- `Versions: no table under ## Versions, but steps set version:`
- `Versions: <CC-SS> sets <pkg> <to> but no row says so`
- `Versions: row <pkg> <from> → <to> (<CC-SS>) matches no step's version:`
- `Versions: row <pkg> (<CC-SS>) starts from <from>, expected <expected>`

A row whose `To` differs from its step's `version:` yields both the second and the third.

## Decisions

D26.
