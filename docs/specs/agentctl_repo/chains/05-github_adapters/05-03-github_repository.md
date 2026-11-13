---
id: 05-03
title: "GitHubRepository adapter"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D11, D27]
read: []
files:
  - tool/agentctl/lib/src/github/data/repositories/github_repository.dart
  - tool/agentctl/lib/src/orchestrator/github.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/feature_finish_test.dart test/publish_plan_test.dart test/secrets_test.dart test/stack_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): GitHubRepository from GhCli"
---
# 05-03 · GitHubRepository adapter

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/gh_cli|GhCli]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`GitHubRepository` implements [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] natively; `GhCli` is a thin forwarder.

## Do

- Move `GhCli`'s PR, comment, review and reply methods and their helpers (`_once`, markers, `_bodies`, `_postOnce`, default-branch cache) into `GitHubRepository(Workspace ws, InfraRetry retry) implements GitHubRepositoryInterface`, returning `Either`; it owns a `GitHubIssues` and forwards the issue half to it. Both parameters are in the run scope, so the container can build it.
- `review`'s fold fallback keeps rethrowing an exhausted retry: on `Failure.infra` it returns that `Left`.
- Annotate `@Injectable(as: GitHubRepositoryInterface)`. `GhCli` forwards every `GitHub` method to a `GitHubRepository` with `.orThrow()`. Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.
- If `orchestrator/github.dart` ends at 400 lines or fewer and its entry is still listed, drop it (D27).

## Don't

- Don't change `entry.dart`, `agentctl.dart` or `secrets.dart` (05-05).
- Don't change a `gh` argument or text.
- Don't turn a `jsonDecode` `FormatException` into `Failure.parse`: it still propagates as today.
