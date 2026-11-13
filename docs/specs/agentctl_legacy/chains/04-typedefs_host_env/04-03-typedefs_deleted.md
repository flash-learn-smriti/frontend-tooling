---
id: 04-03
title: "tracking by the interfaces; board.dart and github.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/tracking.dart
  - tool/agentctl/lib/src/orchestrator/board.dart
  - tool/agentctl/lib/src/orchestrator/github.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/tracking_test.dart test/secrets_test.dart"
forbid: ['\btypedef (GitHub|Board)\b']
commit: "refactor(agentctl): delete the GitHub and Board typedefs"
---
# 04-03 · tracking by the interfaces; board.dart and github.dart deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_hub|GitHub]] · [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]].

## Goal

The `GitHub` and `Board` typedefs are gone with the last two legacy barrels (requirement 3).

## Do

- `tracking.dart`: the types `GitHub` and `Board` become the interfaces, as in 03-04.
- Delete `lib/src/orchestrator/board.dart` and `lib/src/orchestrator/github.dart`; every remaining importer (lib and test, `test/secrets_test.dart` included) imports the interfaces and `github/domain/entities/github_entities.dart` directly, imports and type names only.
- Regenerate: the container names the `GitHub` alias today.

## Don't

- Don't add another alias for either interface.
