---
id: 09-07
title: "The line-cap allowlist deleted"
packages: [tool/agentctl]
tdd: none
decisions: [D2, D20, D28]
read: []
files:
  - tool/agentctl/lib/src/core/layout/line_cap.dart
  - tool/agentctl/AGENTS.md
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/line_cap_test.dart"
forbid: ['\bprint\(', '\blineCapAllowlist\b']
commit: "refactor(agentctl): the line-cap allowlist is gone"
---
# 09-07 · The line-cap allowlist deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`lineCapAllowlist` and the `allowlist` parameter no longer exist; no hand-written `lib/` file is over 400 lines (A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/core/layout/line_cap.dart`: delete `lineCapAllowlist`, the `allowlist` parameter and the stale-entry loop; `lineCapIssues(Map<String, int> lineCounts)` reports each non-generated path over `lineCap`, message unchanged.
- Delete `test/core/layout/line_cap_allowlist_test.dart` (09-06); no other test changes.
- `tool/agentctl/AGENTS.md`, **Line cap**: hand-written `lib/` files stay at or under 400 lines with no exceptions; split a file in the change that would push it over.

## Don't

- Don't edit a test file: this step may only delete one.
- Don't touch any other `AGENTS.md` section.
