---
id: 05-06
title: "Board flips to the Either interface"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D9, D13, D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/board.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/board_test.dart test/feature_run_test.dart test/lifecycle_test.dart test/publish_milestone_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): Board is the Either interface"
---
# 05-06 · Board flips to the Either interface

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/test_support|test support]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The throwing `Board` interface is gone: `Board` is a `typedef` of [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]].

## Do

- Delete the `Board` interface; add `typedef Board = BoardRepositoryInterface;` (`ponytail:`); `GhBoard` becomes `class GhBoard extends BoardRepository` with today's constructor, calling `super(Workspace(cwd, shell), config, retry: retry)`, removed in 07-08.
- Move `test/_fake_board.dart` to `test/support/fake_board.dart`: `FakeBoard extends Fake implements BoardRepositoryInterface`, same recording fields. Fix its importers; delete the old file.
- `test/board_test.dart` wraps `GhBoard` in a test-only throwing helper as 05-05 did for `GhCli`, so its assertions stay.

## Don't

- Don't touch a call site.
- Don't change `BoardConfig` or `BoardStatus`.
