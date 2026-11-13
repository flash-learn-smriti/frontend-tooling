---
id: 20-02
title: "orchestrator/entry.dart loses its construction exemption"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D7]
read: []
files:
  - tool/agentctl/lib/src/core/layout/construction_rules.dart
stubs: |
  // lib/src/core/layout/construction_rules.dart — not a tdd-stub: constructionIssues keeps its signature.
tests:
  - file: tool/agentctl/test/core/layout/construction_rules_test.dart
    cases:
      - "orchestrator/entry.dart constructing BoardRepository is reported (A4)"
exemplar: tool/agentctl/test/core/layout/construction_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): orchestrator/entry.dart has no construction exemption"
---
# 20-02 · orchestrator/entry.dart loses its construction exemption

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/layout_rules|layout rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Only `data/`, `core/di/` and `lib/agentctl.dart` may construct a data class (A4, D6).

## Do

- `_exempt`: delete `path == 'lib/src/orchestrator/entry.dart'`.
- `test/core/layout/construction_rules_test.dart`: rename `lib/agentctl.dart and orchestrator/entry.dart may construct (A8)` to `lib/agentctl.dart may construct (A8)` and drop its `entry.dart` source line (its `isEmpty` expectation stays); add the case below with A4's `BoardRepository` source.

## Don't

- Don't add another exemption.
