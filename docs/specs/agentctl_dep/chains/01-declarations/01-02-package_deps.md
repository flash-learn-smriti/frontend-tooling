---
id: 01-02
title: "Step reads version: and deps: per package"
packages: [tool/agentctl]
tdd: strict
decisions: [D10, D31]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/package_deps.dart
  - tool/agentctl/lib/src/plan/domain/entities/step.dart
stubs: |
  // lib/src/plan/domain/entities/package_deps.dart
  @freezed
  abstract class PackageDeps with _$PackageDeps {
    const PackageDeps._();
    const factory PackageDeps({
      @Default([]) List<String> add,
      @Default([]) List<String> remove,
    }) = _PackageDeps;
    bool get isEmpty => throw UnimplementedError('tdd-stub');
  }
  // lib/src/plan/domain/entities/step.dart, on Step
  /// `version:` per package.
  Map<String, String> get versions => throw UnimplementedError('tdd-stub');
  /// `deps:` per package.
  Map<String, PackageDeps> get deps => throw UnimplementedError('tdd-stub');
  /// Whether the deps phase has anything to apply.
  bool get declaresDeps => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/entities/package_deps_test.dart
    cases:
      - "a one-package step's scalar version: is keyed by its package (A13)"
      - "a multi-package step's version: map is read per package (A17)"
      - "a one-package step's deps: add and remove lists are keyed by its package (A1)"
      - "a multi-package step's deps: map is read per package (A17)"
      - "a step with neither key declares nothing (A4)"
      - "a scalar version: on a multi-package step reads as no versions (A17)"
exemplar: tool/agentctl/test/chain/domain/entities/finding_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/entities/package_deps_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): Step reads version: and deps: per package"
---
# 01-02 · PackageDeps and the Step getters

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_deps|PackageDeps]].

## Goal

Code reads a step's planned versions and dependency changes per package, in the one-package and
the multi-package form (A1, A4, A13, A17).

## Do

- `lib/src/plan/domain/entities/package_deps.dart`: `PackageDeps` of the stubs; `isEmpty` is
  both lists empty.
- `step.dart`: `versions`, `deps` and `declaresDeps` exactly as the PackageDeps note says; list
  entries become strings with `'$e'`. Keep the file under 400 lines.
- Regenerate and commit the freezed part of `package_deps.dart` (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Tests build steps with `Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n<yaml>\n---\n')`:
  `packages: [demo]` with `version: 0.2.0` and with `deps: {add: [a:^1.0.0], remove: [b]}`;
  `packages: [design, core]` with `version: {design: 7.16.0, core: 2.9.0}`, with
  `deps: {design: {add: [a:^1.0.0]}}` and with `version: 1.0.0` (no versions).
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't report shape problems here (unknown keys, a scalar on a multi-package step); getters stay
  lenient and the shape rule reports (01-03).
- Don't change any existing `Step` getter.
