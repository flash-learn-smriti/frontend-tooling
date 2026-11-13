---
tags:
  - spec-note
topic: agentctl_legacy
kind: component
---
# GitRepositoryInterface

The git port every caller uses instead of `ws.git`. This feature adds eight methods and `GitFor`.

Where it lives: `tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart`;
implemented by `GitRepository` in `tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart`
over `ws.git` (the pinned git dir and the `-c` hardening apply).

## Facts

All return `Future<Either<Failure, T>>` and run exactly the argv the old call sites ran:

| Method | git | Right | Left |
| --- | --- | --- | --- |
| `topLevel()` | `rev-parse --show-toplevel` | stdout trimmed | `Failure.gate('not inside a git repository')` |
| `showFile(String rev, String path)` | `show <rev>:<path>` | stdout, or `null` when git exits non-zero | never |
| `mergeBase(String a, String b)` | `merge-base <a> <b>` | stdout trimmed | `Failure.gate(<git's output>)` |
| `listFiles(List<String> paths)` | `ls-files -z --cached --others --exclude-standard`, then `-- <paths>` when not empty | the non-empty NUL-split entries | `Failure.gate('git ls-files failed: <stderr>')` |
| `mainWorktree()` | `worktree list --porcelain` | the first `worktree <path>` entry, or `null` | never |
| `commonDir()` | `rev-parse --git-common-dir` | stdout trimmed (empty when git fails) | never |
| `configValue(String key)` | `config --get <key>` | stdout trimmed, `null` when empty | never |
| `commitsOn(String rev)` | `log --format=%H%x1f%s%x1f%B%x1e <rev>` | `parseLog(stdout)` | `Failure.gate('git log <rev> failed: <stderr>')` |

- `typedef GitFor = GitRepositoryInterface Function(Workspace ws);` sits beside the interface.
  `lib/agentctl.dart` and the run-chain entry give `(w) => GitRepository(w, retry)`.
- Callers keep today's error text (A10): `orThrow()` where the Left already holds it, else a
  `GateError` with today's prefix and the Left's message; and today's tolerance where a call's
  exit code was ignored (`toNullable()`, an empty value).
- `MockGitRepositoryInterface` (`test/support/mocks.dart`) needs a stub for each new method a
  mock-based test now reaches; no hand-written fake implements the interface.

## Decisions

D10, D12, D22.
