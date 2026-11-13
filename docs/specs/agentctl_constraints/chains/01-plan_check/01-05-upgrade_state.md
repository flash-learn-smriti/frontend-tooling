---
id: 01-05
title: "plan-check checks upgrade: against the pubspec in plan order"
packages: [tool/agentctl]
tdd: strict
decisions: [D7, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/dep_state_rules.dart
stubs: |
  // dep_state_rules.dart — not a tdd-stub: depStateIssues keeps its signature.
tests:
  - file: tool/agentctl/test/plan/domain/dep_state_rules_test.dart
    cases:
      - "rejects adding a package the baseline already depends on, pointing at upgrade: (A3)"
      - "rejects adding a package an earlier step added, pointing at upgrade: (A3)"
      - "accepts an upgrade to a new constraint and rejects one equal to the current constraint (A3)"
      - "rejects an upgrade of a package not depended on, including one an earlier step removed (A3)"
      - "rejects an upgrade of a dependency with no pub.dev constraint (A3)"
      - "an earlier step's upgrade or add sets the constraint a later upgrade is compared with (A3)"
exemplar: tool/agentctl/test/plan/domain/dep_state_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/dep_state_rules_test.dart"
forbid: ['\bprint\(', 'changing a constraint is out of scope']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): plan-check checks upgrade: in plan order"
---
# 01-05 · Upgrade state

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/package_baseline|PackageBaseline]] · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]].

## Goal

`depStateIssues` rejects an upgrade of a package not depended on from pub.dev, or to a constraint semantically equal to the current one, tracking constraints in plan order (A3).

## Do

- Replace the per-package name set with a map name → constraint (`String?`, null for no pub.dev constraint), seeded from the baseline's `deps ∪ devDeps` with values from its `constraints`.
- Per step and package, in this order: removes (as today, dropping the key); upgrades — absent: `deps: <pkg> does not depend on <name>`; null constraint: `deps: upgrade: <pkg> does not depend on <name> from pub.dev`; `sameConstraint(new, current)` (`package:agentctl/src/plan/domain/version_constraints.dart`): `deps: upgrade: <name> is already <current> in <pkg>`; else store the new one; then adds, storing `DepEntry.constraint` (a rejected add leaves the stored value). Every message is prefixed `<step.path>: ` as today; entries `DepEntry.parse` rejects, and upgrade entries without a constraint, are skipped (01-02 reports them).
- The add message becomes `deps: <pkg> already depends on <name>; change its constraint with upgrade:`. The characterize rule reads the map's keys, unchanged otherwise. Update the doc comment.
- Tests: rewrite the existing cases `rejects adding a package the baseline already depends on` and `rejects adding a package an earlier step added` as the first two above, with the new message. The `demo` baseline becomes A3's: `deps: {'collection', 'fpdart', 'local'}`, `constraints: {'collection': '^1.19.0', 'fpdart': '^1.2.0'}`; messages read `in demo`.
- `test/support/plan_builders.dart`, `planStep`: add `List<String> upgrade = const []`, write `  upgrade: [...]` (each entry quoted, like `add`) inside `deps:`, and write the `deps:` block when any of the three lists is non-empty. The file's `_step` helper forwards `upgrade:`.

## Don't

- Don't check workspace or Flutter SDK names here: 01-02 rejects them by shape.
- Don't intersect constraints across workspace members (D11).
