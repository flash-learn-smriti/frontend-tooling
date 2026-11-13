---
id: 01-01
title: "core/di may import any area, core/cli an area's domain"
packages: [tool/agentctl]
tdd: strict
version: 0.90.1
decisions: [D5, D6]
read: []
files:
  - tool/agentctl/lib/src/core/layout/layout_rules.dart
stubs: |
  // lib/src/core/layout/layout_rules.dart — not a tdd-stub: importIssues keeps its signature.
tests:
  - file: tool/agentctl/test/core/layout/import_rules_test.dart
    cases:
      - "a core/di file importing an area's domain, data or presentation raises nothing (A3)"
      - "a core/cli file importing an area's domain raises nothing (A3)"
      - "a core/cli file importing an area's data or presentation is reported as a non-domain import (A3)"
exemplar: tool/agentctl/test/core/layout/placement_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/import_rules_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "refactor(agentctl): core/di and core/cli may import areas"
---
# 01-01 · core/di may import any area, core/cli an area's domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/layout_rules|layout rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`importIssues` lets the composition root import any area and the CLI base an area's `domain/`, so the legacy files `core/` uses can move into areas (A3).

## Do

- `importIssues`: skip area targets for a file under `lib/src/core/di/`; for one under `lib/src/core/cli/` accept an area's `domain/` and report any other area file as `core/cli imports an area's non-domain file <target>`; every other `core/` file keeps `core imports area file <target>`. Update the function's doc comment.
- `test/core/layout/import_rules_test.dart`: add the three cases with A3's sources and texts.
- Same file, the existing case `a core file importing any area is reported (A6)`: its source becomes `'lib/src/core/failure_bridge.dart': "import '../plan/domain/a.dart';\nimport 'failure.dart';\n"` and its `startsWith` expectation `lib/src/core/failure_bridge.dart:1: `; its name and assertion count stay (D6).

## Don't

- Don't touch `placementIssues` or the area-to-area rules.
- Don't exempt `core/layout/` or any other `core/` folder.
