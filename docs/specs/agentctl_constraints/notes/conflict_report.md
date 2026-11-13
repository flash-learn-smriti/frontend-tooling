---
tags:
  - spec-note
topic: agentctl_constraints
kind: rule
---
# conflict report

The text a failed `pub add` or `pub remove` returns when pub's output contains `version solving failed`. It names what pins the packages of the failed call without parsing pub's prose.

Where it lives: `solveConflict` and `unresolvable` in `tool/agentctl/lib/src/gates/domain/solve_conflict.dart` (new); [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]] prefixes it with `<tool> pub <verb> failed in <dir>: `.

With pins found (lines joined by `\n`):

```
version solving failed (a plan defect, not an outage)
Other pubspecs that list path:
- packages/b/pubspec.yaml: path >=1.8.0 <1.9.2
pub:
Because b depends on path >=1.8.0 <1.9.2 and demo depends on path ^1.9.2, version solving failed.
```

With no line found, the second line is `No other pubspec lists path; the conflict is transitive: see pub's output.` and no `- ` lines follow; `pub:` and pub's text come next as above.

## Facts

- `names` are every package name of the failed call (upgrades and adds of a `pub add`), joined by `, ` in call order on the header line.
- Scanned: each member of the root pubspec's `workspace:` list in that order, except the failing `dir`; then the root `pubspec.yaml`. In each: `dependencies`, then `dev_dependencies`; the root also `dependency_overrides`. A line per name per section that lists it with a **string** value: `- <dir>/pubspec.yaml: <name> <constraint>` for a member, `- pubspec.yaml: <name> <constraint>` for the root's `dependencies` and `dev_dependencies`, `- pubspec.yaml dependency_overrides: <name> <constraint>` for its overrides. Only names of the failed call are listed: an override of another package is not. A map or null value (sdk, path, workspace) is skipped.
- Pub's text: from its first line whose trimmed text starts with `Because` to the end, at most 40 lines; with no such line, `tail(output, 15)`.
- `unresolvable(text)` is `text.contains('version solving failed')`; `solveConflict` is null when `unresolvable(output)` is false.

## Decisions

D4, D5, D13, D14.
