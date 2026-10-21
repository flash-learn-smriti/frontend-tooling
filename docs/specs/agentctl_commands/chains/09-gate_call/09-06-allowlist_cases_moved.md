---
id: 09-06
title: "Allowlist cases moved; the package guide's layout"
packages: [tool/agentctl]
tdd: refactor
decisions: [D20, D28]
read: []
files:
  - tool/agentctl/lib/src/core/layout/line_cap.dart
  - tool/agentctl/AGENTS.md
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/line_cap_test.dart test/core/layout/line_cap_allowlist_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): allowlist tests on their own; AGENTS.md layout"
---
# 09-06 · Allowlist cases moved; the package guide's layout

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

Every test that needs the allowlist sits in one file a later step can delete, the line cap is checked without it, and the package guide describes the new layout (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/core/layout/line_cap.dart`: `lineCapIssues`' `allowlist` becomes optional (`Set<String> allowlist = const {}`); `lineCapAllowlist` is already empty (08-06).
- New `test/core/layout/line_cap_allowlist_test.dart`, moved word for word: from `line_cap_test.dart` 'an allowlisted file over the cap passes (A8)', 'an allowlisted file at or under the cap is reported stale (A8)', 'an allowlisted path missing from the tree is reported stale (A8)'; from `structure_test.dart` 'no lib file is over the line cap off the allowlist and no allowlist entry is stale (A9)', 'claude.dart, repo.dart and github.dart are off the line-cap allowlist (A12)', 'config.dart is off the line-cap allowlist (A12)', with a copy of `structure_test.dart`'s `_sources` and `_expectNone`. Delete them from their old files.
- `line_cap_test.dart`'s other cases drop `allowlist: {}`; `structure_test.dart` gains 'no hand-written lib file is over the line cap (A11)': `_expectNone(lineCapIssues(counts))` over the same counts.
- `tool/agentctl/AGENTS.md`, **Layout** only: the areas include `feature`; `core/` holds `cli/` (the command base classes and runner) beside `di/` and `layout/`; each command is one class in `<area>/presentation/commands/<name>_command.dart` registered with `@Injectable(as: AgentctlCommand)`, so a new command is a new file.

## Don't

- Don't touch any other `AGENTS.md` section (the **Line cap** section changes in 09-07).
