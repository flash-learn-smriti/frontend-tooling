---
id: 02-03
title: "No add of a dependency, no remove of a non-dependency"
packages: [tool/agentctl]
tdd: strict
decisions: [D7, D9, D22, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/dep_state_rules.dart
stubs: |
  // lib/src/plan/domain/dep_state_rules.dart
  /// In plan order from [baselines]: no add of a package already depended
  /// on, no remove of one that isn't, and a characterize step in a Flutter
  /// package without `fuzz_support` adds `dev:fuzz_support`.
  List<String> depStateIssues(
    Plan plan,
    Map<String, PackageBaseline> baselines,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/dep_state_rules_test.dart
    cases:
      - "rejects adding a package the baseline already depends on (A11)"
      - "rejects adding a package an earlier step added (A11)"
      - "rejects removing a package that is no dependency and accepts removing one an earlier step added (A11)"
      - "rejects a characterize step in a Flutter package without fuzz_support (A12)"
      - "accepts a characterize step that adds dev:fuzz_support or follows a step that did (A12)"
      - "exempts a characterize step in a pure Dart package (A12)"
exemplar: tool/agentctl/test/chain/domain/review_batches_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/dep_state_rules_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check's dependency state rules"
---
# 02-03 · Dependency state rules

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/deps_declaration|deps declaration]] ·
[[specs/agentctl_dep/notes/package_baseline|PackageBaseline]] · [[specs/agentctl_dep/notes/dep_entry|DepEntry]].

## Goal

A plan never adds a dependency a package already has, never removes one it lacks, and gives
every Flutter `characterize` step `fuzz_support` (A11, A12).

## Do

- `lib/src/plan/domain/dep_state_rules.dart`: `depStateIssues` of the stubs, with the state
  messages of the deps declaration note, each prefixed `'${step.path}: '`. Start each package
  from its baseline's `deps ∪ devDeps` (empty and not Flutter without a baseline); per step,
  apply `remove:` then `add:` names (from `DepEntry.parse`; skip entries it rejects).
- The `fuzz_support` check runs after the step's own adds, only for `tdd: characterize`, a
  baseline with `flutter: true` and a package other than `fuzz_support`.
- Tests build plans in memory as 02-01's do. Baselines: `demo` (Flutter, deps `{collection}`),
  `tool/agentctl` (not Flutter, no deps). Values: add `collection:^1.19.0` to `demo`;
  01-01 adds `equatable:^2.0.0`, 01-02 adds it again; remove `equatable` with no earlier add,
  then 01-01 adds and 01-02 removes it (no issue); a characterize `demo` step with no adds, with
  `dev:fuzz_support`, after an earlier step added it; a characterize `tool/agentctl` step.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't report malformed entries; the shape rule does (01-03).
