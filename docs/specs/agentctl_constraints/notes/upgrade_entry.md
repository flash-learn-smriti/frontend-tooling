---
tags:
  - spec-note
topic: agentctl_constraints
kind: rule
---
# upgrade entry

One entry of a step's `deps: upgrade:` list: `name:constraint`, for a pub.dev package the step's package already lists in `dependencies` or `dev_dependencies`. It rewrites that constraint in place; tightening, loosening and raising are all one list.

Where it lives: parsed by `DepEntry.parse` (`tool/agentctl/lib/src/plan/domain/entities/dep_entry.dart`), read into [[specs/agentctl_constraints/notes/package_deps|PackageDeps]]`.upgrade`, checked by `depsShapeIssues` (`deps_rules.dart`) and `depStateIssues` (`dep_state_rules.dart`), applied by [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]].

```yaml
deps:
  remove: [equatable]
  add: ["collection:^1.19.0"]
  upgrade: ["path:^1.9.0", "args:^2.5.0"]
```

## Facts

- No `dev:` prefix: the section comes from the pubspec, and the applier sends `dev:` itself for a dev dependency, because `pub add args:^2.5.0` without it moves `args` into `dependencies`.
- The constraint grammar is `DepEntry`'s (`V`, `^V`, one or two comparators); `any` and a missing constraint are rejected.
- A name may appear in `upgrade:` or in `add:`/`remove:` of a step, never both. `remove:` + `add:` of one name stays legal: it is how a package moves between sections.
- A multi-package (human) step keys `upgrade:` by package, as it does `add:` and `remove:`.

## Decisions

D2, D3, D10.
