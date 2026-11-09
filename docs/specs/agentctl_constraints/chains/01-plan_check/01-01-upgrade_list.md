---
id: 01-01
title: "deps: reads an upgrade: list per package"
packages: [tool/agentctl]
tdd: strict
version: 0.91.0
decisions: [D2]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/package_deps.dart
  - tool/agentctl/lib/src/plan/domain/entities/step.dart
stubs: |
  // entities/package_deps.dart — not a tdd-stub: the field is added and
  // regenerated in red; isEmpty and Step._packageDeps ignore it until green.
  const factory PackageDeps({
    @Default([]) List<String> add,
    @Default([]) List<String> remove,
    @Default([]) List<String> upgrade,
  }) = _PackageDeps;
tests:
  - file: tool/agentctl/test/plan/domain/entities/package_deps_test.dart
    cases:
      - "a one-package step's deps: upgrade list is keyed by its package (A1)"
      - "a multi-package step's upgrade: is read per package (A1)"
      - "a step whose deps: holds only upgrade: declares deps (A1)"
      - "a deps: without upgrade: reads an empty upgrade list (A1)"
passes_at_red:
  - "a deps: without upgrade: reads an empty upgrade list (A1)"
exemplar: tool/agentctl/test/plan/domain/entities/package_deps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/entities/package_deps_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): deps: reads an upgrade: list"
---
# 01-01 · The upgrade list

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/package_deps|PackageDeps]] · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]].

## Goal

A step's `deps:` carries its `upgrade:` strings into `Step.deps`, and a step whose only change is an upgrade still runs the deps phase (A1).

## Do

- `package_deps.dart`: add `@Default([]) List<String> upgrade` to the factory and make `isEmpty` require all three lists empty. Update the class comment to name `upgrade:`. Regenerate with `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root.
- `step.dart`, `_packageDeps`: read `m['upgrade']` exactly as `add` and `remove` are read (a List, each element `'$e'`).
- Tests go in the existing `package_deps_test.dart`, beside its cases, with the A1 YAML.

## Don't

- Don't validate entries here: the shape rules are 01-02's, the state rules 01-05's.
- Don't touch `DepsApplier`; applying upgrades is 02-02's (`deps_applier_test.dart`).
