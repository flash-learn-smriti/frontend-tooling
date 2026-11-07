---
id: 07-03
title: "mergeBase and commitsOn"
packages: [tool/agentctl]
tdd: strict
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // lib/src/workspace/domain/repositories/git_repository_interface.dart — each also overridden in
  // lib/src/workspace/data/repositories/git_repository.dart, throwing UnimplementedError('tdd-stub')
  Future<Either<Failure, String>> mergeBase(String a, String b);
  Future<Either<Failure, List<TrailerCommit>>> commitsOn(String rev);
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_history_test.dart
    cases:
      - "mergeBase answers the merge base of two refs (A7)"
      - "mergeBase of an unknown ref is a gate failure holding git's output (A7)"
      - "commitsOn answers every commit reachable from the revision, newest first, with trailers (A8)"
      - "commitsOn of an unknown revision is a failure (A8)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/repositories/git_repository_history_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git mergeBase and commitsOn"
---
# 07-03 · mergeBase and commitsOn

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The git port answers a merge base and the commits on a revision (A7, A8).

## Do

- The interface and `GitRepository`: `mergeBase` and `commitsOn`, as the note's table gives them; `commitsOn` parses with `parseLog` from `orchestrator/trailers.dart`.
- `test/workspace/data/repositories/git_repository_history_test.dart`: the cases below.

## Don't

- Don't reuse `commitsSince`' format: `commitsOn` has no `%cI` field.
