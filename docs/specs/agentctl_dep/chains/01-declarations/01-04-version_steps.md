---
id: 01-04
title: "Version arithmetic: well-formed and next"
packages: [tool/agentctl]
tdd: strict
decisions: [D3, D24]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/version_steps.dart
stubs: |
  // lib/src/plan/domain/version_steps.dart
  /// `major.minor.patch`, or with [build] `major.minor.patch+build`; digits only.
  bool isVersion(String v, {required bool build}) =>
      throw UnimplementedError('tdd-stub');
  /// [to]'s major.minor.patch is the next patch, minor or major of [from]'s.
  bool isNextCore(String from, String to) => throw UnimplementedError('tdd-stub');
  /// [to]'s build number is [from]'s plus one, or neither has one.
  bool isNextBuild(String from, String to) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/version_steps_test.dart
    cases:
      - "isNextCore accepts the next patch, minor and major of 0.1.0 (A13)"
      - "isNextCore rejects a skipped minor, the same version, a lower one and a minor that keeps its patch (A13)"
      - "isNextBuild accepts 0.5.9+0 to 0.5.10+1 and rejects +0 and a dropped build (A14)"
      - "isNextBuild rejects a build number on a version that had none (A14)"
      - "isVersion accepts 0.2.0 and 0.5.10+1 only in their form and rejects 0.2, v1.0.0 and 1.0.0-dev (A13)"
exemplar: tool/agentctl/test/chain/domain/review_batches_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/version_steps_test.dart"
forbid: ['\bprint\(', 'pub_semver']
commit: "feat(agentctl): version arithmetic for the plan's versions"
---
# 01-04 · Version steps

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/version_rules|version rules]].

## Goal

Pure functions tell a well-formed version, the next semver step and the next build number apart
(A13, A14).

## Do

- `lib/src/plan/domain/version_steps.dart`: the three functions of the stubs with the semantics of
  the version rules note. `isNextCore` and `isNextBuild` return false (never throw) on input that
  is not well-formed.
- Test values: `isNextCore('0.1.0', x)` true for `0.1.1`, `0.2.0`, `1.0.0`; false for `0.3.0`,
  `0.1.0`, `0.0.9`, and `isNextCore('0.1.1', '0.2.1')` false; `isNextBuild('0.5.9+0', '0.5.10+1')`
  true, `'0.5.10+0'` and `'0.5.10'` false; `isNextBuild('0.1.0', '0.2.0+1')` false and
  `('0.1.0', '0.2.0')` true; `isVersion('0.2.0', build: false)` true, `('0.2.0', build: true)`
  false, `('0.5.10+1', build: true)` true, `('0.5.10+1', build: false)` false.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't add `pub_semver`; parse with a regex and `int.parse`.
