---
id: 12-04
title: "System adapters are built at the edges"
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/core/layout/construction_rules.dart
stubs: |
  // lib/src/core/layout/construction_rules.dart — not a tdd-stub: constructionIssues keeps its signature.
tests:
  - file: tool/agentctl/test/core/layout/construction_rules_test.dart
    cases:
      - "a system adapter built outside data/, core/di/ and lib/agentctl.dart is reported (A4)"
      - "a system adapter built in data/, core/di/ or lib/agentctl.dart is not reported (A4)"
passes_at_red:
  - "a system adapter built in data/, core/di/ or lib/agentctl.dart is not reported (A4)"
exemplar: tool/agentctl/test/core/layout/construction_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): system adapters are built at the edges"
---
# 12-04 · System adapters are built at the edges

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/layout_rules|layout rules]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

A system adapter built outside `data/`, `core/di/` and `lib/agentctl.dart` fails the structure test (A4).

## Do

- `constructedOnlyInData`: add `IoFileStore`, `SystemClock`, `IoProcessControl`, `IoLockStore`, `IoConfigFiles`, `IoHostEnvironment`.
- `test/core/layout/construction_rules_test.dart`: the two cases below, with A4's sources (one source line per adapter).

## Don't

- Don't remove the `orchestrator/entry.dart` exemption yet (20-02).
