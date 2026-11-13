---
id: 02-02
title: "Git repository: refs and status"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5, D17]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  abstract interface class GitRepositoryInterface {
    Future<Either<Failure, String>> out(List<String> args);
    Future<Either<Failure, ProcResult>> run(List<String> args, {String? cwd});
    Future<Either<Failure, String>> branch();
    Future<Either<Failure, String>> head();
    Future<Either<Failure, bool>> branchExists(String name);
    Future<Either<Failure, List<String>>> dirty();
  }
  // tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
  class GitRepository implements GitRepositoryInterface {
    GitRepository(this.ws, this.retry);
    final Workspace ws;
    final InfraRetry retry;
    // every member: => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
    cases:
      - "out returns git's trimmed stdout (A4)"
      - "out returns Failure.gate 'git <args> failed: <stderr>' when git fails (A4)"
      - "run returns a failing command's exit code and output as a Right"
      - "branch and head name the checked-out branch and commit"
      - "branchExists is true for a local branch and false for a missing one"
      - "dirty lists modified, added, deleted, renamed and untracked paths as Git.dirty does (A4)"
exemplar: tool/agentctl/test/self_hosting_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/repositories/git_repository_refs_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git repository refs and status"
---
# 02-02 · Git repository: refs and status

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/test_support|test support]].

## Goal

The first half of [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]: raw commands, refs and the dirty list, as `Either`.

## Do

- The two files of `stubs:`; each method copies today's `Git` logic from `lib/src/git.dart`, running git with `ws.git(...)`.
- A failing git command is `Left(Failure.gate('git ${args.join(' ')} failed: ${r.stderr}'))`, the text `Git.out` throws today ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).
- `run` returns `Right(ProcResult)` whatever the exit code; mark `out` and `run` `ponytail:` as the escape hatch (D17).
- Add `MockGitRepositoryInterface` to `test/support/mocks.dart`. Tests use `Fixture.create()` (real git).

## Don't

- Don't touch `Git` or `Repo` (02-06).
- Don't add the container annotation yet (02-05).
