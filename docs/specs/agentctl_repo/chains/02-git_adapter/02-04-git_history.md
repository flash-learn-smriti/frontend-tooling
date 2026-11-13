---
id: 02-04
title: "Git repository: history and merges"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // add to GitRepositoryInterface, and to GitRepository as => throw UnimplementedError('tdd-stub');
  Future<Either<Failure, String?>> findTrailerCommit(Map<String, String> trailers);
  Future<Either<Failure, List<String>>> trailerCommits(Map<String, String> trailers);
  Future<Either<Failure, List<TrailerCommit>>> commitsSince(String base);
  Future<Either<Failure, bool>> remoteBranchExists(String branch);
  Future<Either<Failure, bool>> isAncestor(String a, String b);
  Future<Either<Failure, MergeOutcome>> merge(String ref, {required String message});
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_history_test.dart
    cases:
      - "findTrailerCommit finds the newest commit carrying every trailer, null when none does"
      - "trailerCommits lists every matching commit newest first"
      - "commitsSince parses the commits on HEAD that are not on base, oldest first"
      - "remoteBranchExists and isAncestor answer from origin's refs and the commit graph"
      - "merge reports merged, then upToDate on a second merge of the same ref"
      - "merge of a conflicting ref aborts and reports conflict, leaving the tree clean"
exemplar: tool/agentctl/test/self_hosting_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/repositories/git_repository_history_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git repository history and merges"
---
# 02-04 · Git repository: history and merges

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]].

## Goal

Trailer lookups and `Repo`'s read-only and merge git calls as `Either` ([[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]).

## Do

- `findTrailerCommit`, `trailerCommits` from `lib/src/git.dart`; `commitsSince`, `remoteBranchExists`, `isAncestor`, `merge` from `orchestrator/repo.dart`, same git arguments.
- `commitsSince` parses with `parseLog` from `orchestrator/trailers.dart`.
- Tests needing a remote add a bare repository as `origin` in a temp dir.

## Don't

- Don't change `Git` or `Repo`.
- Don't retry anything here (02-05).
