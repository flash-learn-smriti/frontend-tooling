---
id: 01-06
title: "The plan-amender keeps the disputed step's upgrade:"
packages: [tool/agentctl]
tdd: strict
decisions: [D8]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
  - tool/agentctl/prompts/plan-amender.md
stubs: |
  // amendment_rules.dart — not a tdd-stub: amendedDepsIssues keeps its signature.
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "in the disputed step a changed, grown or dropped upgrade: is an issue (A8)"
      - "in the disputed step a package new to deps: with upgrade: entries is an issue (A8)"
      - "in the disputed step new add: entries with upgrade: unchanged have no issue (A8)"
      - "a later step's upgrade: may change (A8)"
passes_at_red:
  - "in the disputed step new add: entries with upgrade: unchanged have no issue (A8)"
  - "a later step's upgrade: may change (A8)"
exemplar: tool/agentctl/test/plan/domain/deps_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/amendment_rules_test.dart"
  - "grep -q '`remove:` and `upgrade:` stay' tool/agentctl/prompts/plan-amender.md"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the plan-amender keeps the disputed step's upgrade:"
---
# 01-06 · Amender keeps upgrades

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/package_deps|PackageDeps]].

## Goal

An amendment of the disputed step can no longer change its `upgrade:` list (A8).

## Do

- `amendedDepsIssues`: for a package in `before`, also require `eq.equals(before.upgrade, now.upgrade)`; for a package only in `after`, also require `upgrade.isEmpty`. The message stays `<path>: amends deps: beyond new add: entries`. Update the doc comment to name `upgrade:`.
- `prompts/plan-amender.md`, the bullet starting `In the disputed step`: replace the text `` `remove:` stays. `` with `` `remove:` and `upgrade:` stay as they are. `` and keep the rest of the bullet (` A later` and its next line). Nothing else in the prompt changes.
- Tests: a new `group('upgrade:')` in `amendment_rules_test.dart` reusing the file's own step helpers, with A8's values.

## Don't

- Don't change `addedDeps` or `PlanAmender._applyDeps`: the disputed step never gains an upgrade to apply.
- Don't change `amendableKeys`: `deps` is already amendable.
