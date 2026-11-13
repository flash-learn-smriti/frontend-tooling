---
id: 04-03
title: "GitHub and board Either interfaces"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D8]
read: []
files:
  - tool/agentctl/lib/src/github/domain/repositories/git_hub_repository_interface.dart
  - tool/agentctl/lib/src/github/domain/repositories/board_repository_interface.dart
  - tool/agentctl/lib/src/core/failure_bridge.dart
stubs: |
  // git_hub_repository_interface.dart — not a tdd-stub: the 27 methods of today's GitHub
  // (orchestrator/github.dart), same names and parameters, each returning
  // Future<Either<Failure, T>> where GitHub returns Future<T> (Unit for void).
  abstract interface class GitHubRepositoryInterface { /* … */ }
  // board_repository_interface.dart — likewise for today's Board (orchestrator/board.dart).
  abstract interface class BoardRepositoryInterface { /* … */ }
  // tool/agentctl/lib/src/core/failure_bridge.dart — add; ponytail: transitional, deleted in 07-09
  extension LegacyOrThrow<T> on Future<T> {
    Future<T> orThrow() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/core/legacy_or_throw_test.dart
    cases:
      - "orThrow on a plain future returns its value"
      - "orThrow on a future of an Either still unwraps it beside the passthrough (A1)"
      - "orThrow on a future of an Either still throws its failure beside the passthrough (A1)"
passes_at_red:
  - "orThrow on a future of an Either still unwraps it beside the passthrough (A1)"
  - "orThrow on a future of an Either still throws its failure beside the passthrough (A1)"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/legacy_or_throw_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): GitHub and board Either interfaces"
---
# 04-03 · GitHub and board Either interfaces

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/board_repository_interface|BoardRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]].

## Goal

The `Either` interfaces exist, and a call site can fold with `.orThrow()` before its implementation flips ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).

## Do

- Write both interfaces in full from `GitHub` and `Board` (doc comments included); add `MockGitHubRepositoryInterface` and `MockBoardRepositoryInterface` to `test/support/mocks.dart`.
- In `core/failure_bridge.dart`, beside the other extensions: `LegacyOrThrow.orThrow` returns `this`. Dart picks `FutureFailureOrThrow` for a `Future<Either<Failure, T>>`, the more specific extension (checked while planning). One file, so a caller imports one library for both.
- Mark it `ponytail:` naming 07-09, where it is deleted; its cases live in their own test file so that step can delete them whole.

## Don't

- Don't implement the interfaces yet (05-02 to 05-04).
- Don't change `GitHub` or `Board`.
