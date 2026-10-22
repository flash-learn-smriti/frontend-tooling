---
tags:
  - spec-note
topic: agentctl_dep
kind: rule
---
# deps declaration

How a step declares dependency changes, and what `plan-check` accepts (format 3 only).

```yaml
packages: [feature_deck]
version: 0.58.0
deps:
  add: ["collection:^1.19.0", "dev:fuzz_support", "design"]
  remove: [equatable]
```

A multi-package (human) step keys both by package:
`version: {design: 7.16.0, core: 2.9.0}`, `deps: {design: {add: [...]}}`.

Where it lives: `depsShapeIssues(step, workspacePackages:)` in
`tool/agentctl/lib/src/plan/domain/deps_rules.dart`; state rules in `dep_state_rules.dart`.

## Shape messages (`depsShapeIssues`, no path prefix)

One message per entry, the first that applies, in this order: parse null, SDK package,
workspace package with a constraint, missing or `any` constraint.

- `deps: "<entry>" is not [dev:]name[:constraint] with a pub.dev version constraint` —
  [[specs/agentctl_dep/notes/dep_entry|DepEntry]] parse returned null.
- `deps: <name> needs a version constraint` — a non-workspace name with no constraint or `any`.
- `deps: <name> is a workspace package; name it bare` — a workspace name with a constraint.
- `deps: <name> is a Flutter SDK package` — `flutterSdkPackages`: `flutter`, `flutter_test`,
  `flutter_localizations`, `flutter_driver`, `flutter_web_plugins`, `integration_test`.
- `deps: only add: and remove: lists of strings (found <key>)` — another key, or a non-list.
- `deps: remove: takes bare package names ("<entry>")` — not a valid name (a `:` in it).
- `version: and deps: of a step with several packages are maps keyed by its packages` — a
  scalar `version:` or top-level `add:`/`remove:` on a multi-package step, or a key that is not
  one of its packages.

Workspace packages are the directory names of the root pubspec's `workspace:` entries
(`packages/design` → `design`); none without a root pubspec.

## State messages (`depStateIssues`, prefixed with the step's path)

Applied in plan order from each [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]]
(`deps ∪ devDeps`), removes before adds, as the deps phase does:

- `deps: <pkg> already depends on <name>; changing a constraint is out of scope`
- `deps: <pkg> does not depend on <name>`
- `deps: a characterize step in <pkg> needs add: [dev:fuzz_support]` — only when the baseline
  says `flutter`, the package is not `fuzz_support`, and `fuzz_support` is not a dependency after
  the step's own adds.

## Decisions

D6, D7, D9, D10, D25.
