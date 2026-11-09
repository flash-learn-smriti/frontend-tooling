---
id: 01-03
title: "PackageBaseline reads each dependency's constraint"
packages: [tool/agentctl]
tdd: strict
decisions: [D7]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/package_baseline.dart
stubs: |
  // entities/package_baseline.dart — not a tdd-stub: the field is added and
  // regenerated in red; fromPubspec leaves it empty until green.
  @Default({}) Map<String, String> constraints,
tests:
  - file: tool/agentctl/test/plan/domain/entities/package_baseline_test.dart
    cases:
      - "reads the version, the dependency and dev_dependency names and their constraints (A3)"
      - "keeps a constraint as written and leaves sdk, path and bare workspace entries out (A3)"
      - "a pubspec without dependencies has no constraints (A3)"
passes_at_red:
  - "a pubspec without dependencies has no constraints (A3)"
exemplar: tool/agentctl/test/plan/domain/entities/package_baseline_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/entities/package_baseline_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the package baseline keeps each constraint"
---
# 01-03 · Baseline constraints

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/package_baseline|PackageBaseline]].

## Goal

`PackageBaseline.fromPubspec` records every pub.dev constraint by name, so 01-05 can compare an upgrade with it (A3).

## Do

- Add `@Default({}) Map<String, String> constraints` to the factory (after `devDeps`) and regenerate with `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root.
- `fromPubspec`: fill it from `dependencies` and `dev_dependencies`, an entry per key whose value is a `String`, value as written. Extend the doc comment to say so.
- Tests: rewrite the existing case `reads the version and the dependency and dev_dependency names` as the first case above — the same `_pure` pubspec, the expected value gaining `constraints: {'collection': '^1.19.0', 'test': '^1.0.0'}`. The second case's pubspec: `fpdart: ^1.2.0`, `meta: ">=1.15.0 <2.0.0"`, `flutter: {sdk: flutter}`, bare `design:`, `local: {path: ../local}`; `constraints` equals exactly `{fpdart: ^1.2.0, meta: >=1.15.0 <2.0.0}`. The third: `name: x\n` gives `{}`.

## Don't

- Don't change `deps`, `devDeps`, `flutter` or `version`; the other existing cases keep passing unchanged.
- Don't use the constraints anywhere else in this step: the state rule is 01-05's (`dep_state_rules_test.dart`).
