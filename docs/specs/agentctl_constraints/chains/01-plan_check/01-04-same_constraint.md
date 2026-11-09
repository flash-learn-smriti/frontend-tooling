---
id: 01-04
title: "sameConstraint compares two constraints semantically"
packages: [tool/agentctl]
tdd: strict
deps:
  add: ["pub_semver:^2.2.0"]
decisions: [D6]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/version_constraints.dart
stubs: |
  // lib/src/plan/domain/version_constraints.dart (new)
  /// Whether [a] and [b] allow the same versions; text pub_semver cannot
  /// parse is compared trimmed.
  bool sameConstraint(String a, String b) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/version_constraints_test.dart
    cases:
      - "a caret constraint equals its range, for 1.x and for 0.x (A3)"
      - "an exact version equals the closed range around it (A3)"
      - "constraints allowing different versions differ (A3)"
      - "text pub_semver cannot parse is compared trimmed (A3)"
exemplar: tool/agentctl/test/plan/domain/entities/dep_entry_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/version_constraints_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): compare version constraints semantically"
---
# 01-04 · Same constraint

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/a3_state|A3]].

## Goal

One pure function answers whether an upgrade changes anything, the way pub reads constraints (A3).

## Do

- New `lib/src/plan/domain/version_constraints.dart` with `sameConstraint`: `VersionConstraint.parse` both sides (`package:pub_semver/pub_semver.dart`) and compare with `==`; on a `FormatException` from either, compare `a.trim() == b.trim()`.
- Cases, from A3: `^1.9.0` vs `>=1.9.0 <2.0.0` and `^0.3.0` vs `>=0.3.0 <0.4.0` are the same; `1.9.0` vs `>=1.9.0 <=1.9.0` the same; `^1.9.0` vs `^1.9.1` and `^1.9.0` vs `1.9.0` differ; `" ^x "` vs `^x` the same and `^x` vs `^y` differ.
- The deps phase adds `pub_semver:^2.2.0` to `tool/agentctl/pubspec.yaml` before red; nothing else is needed.

## Don't

- Don't use `sameConstraint` in a rule yet: 01-05 does.
- Don't replace `DepEntry`'s constraint regex with pub_semver.
