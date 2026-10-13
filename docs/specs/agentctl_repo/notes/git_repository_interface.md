---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GitRepositoryInterface

Every git command agentctl runs, as `Either<Failure, T>`.

Where it lives: `tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart`;
`GitRepository` in `tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart`
(with a `part` file for the remote half); `Change` and `MergeOutcome` in
`tool/agentctl/lib/src/workspace/domain/entities/git_entities.dart`.

## Facts

- `GitRepository(Workspace ws, InfraRetry retry)`, `@Injectable(as: GitRepositoryInterface)`.
  It runs git through `ws.git(...)` (hooks and fsmonitor off, pinned `--git-dir`).
- Methods, each with today's `Git`/`Repo` behaviour and text:
  - `out(List<String> args)` gives trimmed stdout; a failure is
    `Left(Failure.gate('git ${args.join(' ')} failed: ${stderr}'))`. `ponytail:` the raw escape
    hatch for the ad-hoc calls (`switch`, `reset --hard`, `merge-base`, …) until the chain split
    and commands features name them.
  - `run(List<String> args, {String? cwd})` gives `Right(ProcResult)` whatever the exit code:
    the replacement for a raw `ws.git(...)` whose caller reads the exit code.
  - From `lib/src/git.dart`: `branch()`, `head()`, `dirty()`, `branchExists(name)`,
    `changesSince(rev)`, `uncommitted()`, `changesIn(commit)`, `trackedChanges()`,
    `untracked()`, `addedLines(rev, {dirs, where})`, `findTrailerCommit(trailers)`,
    `trailerCommits(trailers)`.
  - From `Repo`: `commitsSince(base)` (`List<TrailerCommit>`), `remoteBranchExists(branch)`,
    `isAncestor(a, b)`, `merge(ref, {required message})` (`MergeOutcome`), `fetch()` and
    `push(branch, {force = false})` (`Unit`). `fetch` and `push` retry through
    `InfraRetry.runEither` (labels `git fetch`, `git push <branch>`) with today's texts; a
    rejected push (`rejected` or `stale info` in the output) is
    `Failure.gate('push to <branch> rejected: <output>')`, never transient.
- `Change` becomes freezed (`Change(String status, String path)`, `isTest`, `isDart`,
  `toString` `'$status $path'`); `MergeOutcome` moves beside it; `lib/src/git.dart` and
  `orchestrator/repo.dart` re-export them.
- `Repo` keeps its policy (scope, drift, deletes, secrets, `commit`, `protectedChanges`) and
  throws `Halt`/`GateError` as today; its git is injected.

## Decisions

D3, D7, D17, D19.
