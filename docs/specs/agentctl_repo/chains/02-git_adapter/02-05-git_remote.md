---
id: 02-05
title: "Git repository: fetch and push"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5, D6, D11]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository_remote.dart
stubs: |
  // add to GitRepositoryInterface, and to GitRepository as => throw UnimplementedError('tdd-stub');
  Future<Either<Failure, Unit>> fetch();
  Future<Either<Failure, Unit>> push(String branch, {bool force = false});
  // GitRepository gains @Injectable(as: GitRepositoryInterface) — real, written at red
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_remote_test.dart
    cases:
      - "fetch retries an outage after 5s and then succeeds (A2)"
      - "fetch returns Failure.infra naming git fetch once the budget is spent (A2)"
      - "push of a rejected branch returns Failure.gate 'push to <branch> rejected' without a retry"
      - "push with force sends --force-with-lease on every attempt"
      - "a git failure that is no outage returns a non-transient Failure.gate after one call"
      - "the container resolves GitRepositoryInterface to a GitRepository in a run scope (A7)"
passes_at_red:
  - "the container resolves GitRepositoryInterface to a GitRepository in a run scope (A7)"
exemplar: tool/agentctl/test/repo_retry_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/repositories/git_repository_remote_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git repository fetch and push"
---
# 02-05 · Git repository: fetch and push

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/git_repository|GitRepository]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/infra_retry|InfraRetry]] · [[specs/agentctl_repo/notes/run_scope|run scope]].

## Goal

[[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] is complete and in the container.

## Do

- `fetch` and `push` go in `git_repository_remote.dart`, a `part` of `git_repository.dart`, so neither file passes 400 lines; they copy `Repo.fetch`/`Repo.push` and retry through `retry.runEither` with the labels `git fetch` and `git push <branch>`; the texts and transient flags are today's ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).
- A rejected push (`rejected` or `stale info` in the output) is `Failure.gate('push to $branch rejected: ${r.output}')`, not transient.
- Annotate `GitRepository` with `@Injectable(as: GitRepositoryInterface)` at red; the container test pushes a run scope ([[specs/agentctl_repo/notes/run_scope|run scope]]).
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't change `Repo` (02-06).
- Don't make the constructor parameters optional or named.
