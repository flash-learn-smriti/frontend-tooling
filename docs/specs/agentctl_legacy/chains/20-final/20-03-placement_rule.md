---
id: 20-03
title: "Nothing outside core and the areas"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D11]
read: []
files:
  - tool/agentctl/lib/src/core/layout/layout_rules.dart
stubs: |
  // lib/src/core/layout/layout_rules.dart — not a tdd-stub: placementIssues keeps its signature.
tests:
  - file: tool/agentctl/test/core/layout/placement_rules_test.dart
    cases:
      - "a top-level src file and the commands and orchestrator folders are reported (A2)"
      - "a folder under lib/src that is not core or an area is reported once (A6)"
exemplar: tool/agentctl/test/core/layout/placement_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/placement_rules_test.dart"
forbid: ['\bprint\(', '\blegacyFolders\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): nothing outside core and the areas"
---
# 20-03 · Nothing outside core and the areas

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/layout_rules|layout rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The placement rule rejects a file directly in `lib/src/` and any folder that is not `core` or an area (A1, A2).

## Do

- `placementIssues`: delete `legacyFolders`; a `lib/src/<name>.dart` path reports `lib/src/<name>.dart: not in core or an area`; an unknown folder reports `lib/src/<folder>: not core or an area`, once.
- `test/core/layout/placement_rules_test.dart`: rename `core, legacy folders, top-level src files and lib/agentctl.dart pass (A7)` to `core and lib/agentctl.dart pass (A7)`, its inputs A2's passing paths; rename `a folder under lib/src that is not core, an area or a legacy folder is reported once (A6)` to `a folder under lib/src that is not core or an area is reported once (A6)`, inputs unchanged, plus an expectation that the issue ends `not core or an area`; add the case below with A2's paths and texts (D6).

## Don't

- Don't judge `lib/agentctl.dart`: it stays the package's entry.
