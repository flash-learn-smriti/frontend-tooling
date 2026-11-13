---
id: 01-02
title: "plan-check checks the shape of upgrade: entries"
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D10, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/deps_rules.dart
stubs: |
  // deps_rules.dart — not a tdd-stub: depsShapeIssues keeps its signature.
tests:
  - file: tool/agentctl/test/plan/domain/deps_rules_test.dart
    cases:
      - "accepts upgrade: entries beside add: and remove:, and keyed by package in a multi-package step (A2)"
      - "rejects an upgrade entry with a dev: prefix, without a constraint, or with any (A2)"
      - "rejects an upgrade entry with a non-pub.dev source, a Flutter SDK package or a workspace package (A2)"
      - "rejects a name in both upgrade: and add:, and in both upgrade: and remove: (A2)"
      - "rejects another key under deps: and a remove: entry with a constraint, naming upgrade: among the lists (A2)"
exemplar: tool/agentctl/test/plan/domain/deps_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/deps_rules_test.dart"
forbid: ['\bprint\(', 'only add: and remove:']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): plan-check checks upgrade: entries"
---
# 01-02 · Upgrade shape

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]].

## Goal

`depsShapeIssues` accepts an `upgrade:` list and rejects each malformed entry with the A2 message (A2).

## Do

- `_packageIssues`: accept the key `upgrade` beside `add` and `remove`; both texts of the unknown-key message (the `(found deps)` and `(found $key)` forms) become `deps: only add:, remove: and upgrade: lists of strings (found …)`.
- Add `String? _upgradeIssue(String raw, Set<String> workspacePackages)`, checking in A2's order and returning the first message: a raw starting `dev:`, `DepEntry.parse` null, `flutterSdkPackages`, a workspace package, then a null or `any` constraint.
- After the per-key checks, for each upgrade name (from `DepEntry.parse`) also named by an `add:` entry or a `remove:` entry, add `deps: <name> is in both upgrade: and add:` or `… and remove:`.
- Tests: the existing case `rejects another key under deps: and a remove: entry with a constraint` is rewritten as the fifth case above: key `pin:` instead of `upgrade:` and the new message. The other cases are new, with A2's YAML and texts.

## Don't

- Don't reject `remove:` + `add:` of one name (D10).
- Don't read any pubspec here: whether the package is depended on, and its current constraint, are 01-05's.
