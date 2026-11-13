---
id: 01-03
title: "The shape rule of version: and deps:"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D10, D22, D25]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/deps_rules.dart
stubs: |
  // lib/src/plan/domain/deps_rules.dart
  /// Packages `pub add` cannot name without an `{sdk:}` source.
  const flutterSdkPackages = {
    'flutter', 'flutter_test', 'flutter_localizations',
    'flutter_driver', 'flutter_web_plugins', 'integration_test',
  };
  /// What is wrong with the shape of [step]'s `version:` and `deps:`;
  /// [workspacePackages] are the root pubspec's members by directory name.
  List<String> depsShapeIssues(
    Step step, {
    required Set<String> workspacePackages,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/deps_rules_test.dart
    cases:
      - "accepts collection:^1.19.0, dev:mocktail:^1.0.0, design and dev:fuzz_support (A10)"
      - "rejects path, git and hosted sources and the override: prefix, naming each entry (A10)"
      - "rejects a pub.dev package without a constraint or with any, and a workspace package with one (A10)"
      - "rejects Flutter SDK packages and invalid names (A10)"
      - "rejects another key under deps: and a remove: entry with a constraint (A10)"
      - "rejects a scalar version: or a top-level add: on a multi-package step (A17)"
exemplar: tool/agentctl/test/chain/domain/review_batches_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/deps_rules_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check's shape rule for version: and deps:"
---
# 01-03 · The shape rule

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/deps_declaration|deps declaration]] ·
[[specs/agentctl_dep/notes/dep_entry|DepEntry]] · [[specs/agentctl_dep/notes/package_deps|PackageDeps]].

## Goal

`depsShapeIssues` names every malformed `deps:` entry and every misshapen `version:`/`deps:`
with the shape messages of the deps declaration note (A10, A17).

## Do

- `lib/src/plan/domain/deps_rules.dart`: `flutterSdkPackages` and `depsShapeIssues` of the stubs.
  Read the raw `step.fields['version']` and `step.fields['deps']` for the shape (the getters
  are lenient), parse `add:` entries with `DepEntry.parse`, and emit exactly the note's shape
  messages, without a path prefix, one per offending entry or key.
- A step without `version` or `deps` keys has no issues.
- Tests: steps from `Step.parse`; `workspacePackages: {'design', 'fuzz_support'}`. Each
  rejection case asserts the message (`contains`); the first case asserts no issue at all.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't judge versions' values or whether a package is already a dependency; 02-01 and 02-03 do.
- Don't prefix messages with the step's path; `format3Issues` does (02-05).
