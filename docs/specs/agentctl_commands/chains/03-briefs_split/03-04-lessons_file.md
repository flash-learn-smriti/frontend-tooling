---
id: 03-04
title: "Lessons file"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/lessons_file.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
  - tool/agentctl/lib/src/orchestrator/roles.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/chain/presentation/agents/lessons_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): reading lessons into agents/domain"
---
# 03-04 · Lessons file

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`lessonTags` and `lessonsFor` live in `agents/domain/lessons_file.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/agents/domain/lessons_file.dart`: `lessonTags`, `_lessonLine`, `lessonsFor`, bodies unchanged.
- `lib/src/orchestrator/briefs.dart`: delete them; `stepContext` imports `lessons_file.dart`.
- Repoint `lib/src/chain/presentation/agents/lessons.dart` and `test/orchestrator_units_test.dart` (import-only).
- `lib/src/orchestrator/roles.dart`: its comment naming `lessonTags` in `briefs.dart` names `agents/domain/lessons_file.dart`; no code change there.

## Don't

- Don't merge these into `chain/presentation/agents/lessons.dart`: that class writes lessons, this file reads them.
