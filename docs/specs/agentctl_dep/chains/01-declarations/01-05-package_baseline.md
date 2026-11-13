---
id: 01-05
title: "PackageBaseline reads a pubspec"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D23, D31]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/package_baseline.dart
stubs: |
  // lib/src/plan/domain/entities/package_baseline.dart
  @freezed
  abstract class PackageBaseline with _$PackageBaseline {
    const factory PackageBaseline({
      required String version,
      required Set<String> deps,
      required Set<String> devDeps,
      required bool flutter,
    }) = _PackageBaseline;
    /// A pubspec's version, dependency names and whether it depends on Flutter.
    static Either<Failure, PackageBaseline> fromPubspec(String text) =>
        throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/plan/domain/entities/package_baseline_test.dart
    cases:
      - "reads the version and the dependency and dev_dependency names (A11)"
      - "a bare workspace dependency counts as a dependency (A11)"
      - "flutter is true when an entry is sdk: flutter and false for pure Dart (A12)"
      - "a pubspec without version: gives an empty version (A13)"
      - "unparsable YAML or a non-map document is a parse Failure (A16)"
exemplar: tool/agentctl/test/chain/domain/entities/budgets_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/entities/package_baseline_test.dart"
forbid: ['\bprint\(', 'dart:io', 'usesFlutter']
commit: "feat(agentctl): PackageBaseline reads a pubspec"
---
# 01-05 · PackageBaseline

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

A pubspec's text becomes the version, dependency sets and Flutter flag the plan rules measure
from (A11–A13, A16).

## Do

- `lib/src/plan/domain/entities/package_baseline.dart`: `PackageBaseline` of the stubs;
  `fromPubspec` with `loadYaml`, exactly as the PackageBaseline note says, returning
  `Left(Failure.parse('pubspec.yaml', <reason>))` for a `YamlException` or a non-map document.
- Regenerate and commit its freezed part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Tests: `'name: demo\nversion: 0.1.0\ndependencies:\n  collection: ^1.19.0\n  core:\ndev_dependencies:\n  test: ^1.0.0\n'`
  (version, `{collection, core}`, `{test}`, not Flutter); the same with
  `flutter:\n    sdk: flutter` under `dependencies` (Flutter); `'name: x\n'` (version `''`);
  `'a: [\n'` and `'- a\n'` (parse Failure).
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't read files or git here: the entity is pure; 02-04 reads pubspecs.
- Don't call `usesFlutter` (it takes a `Workspace`); repeat its rule over the parsed map.
