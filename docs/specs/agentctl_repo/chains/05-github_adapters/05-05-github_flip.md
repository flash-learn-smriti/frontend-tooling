---
id: 05-05
title: "GitHub flips to the Either interface"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D9, D10, D13, D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/github.dart
  - tool/agentctl/lib/src/orchestrator/secrets.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/feature_finish_test.dart test/publish_plan_test.dart test/secrets_test.dart test/stack_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): GitHub is the Either interface"
---
# 05-05 · GitHub flips to the Either interface

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/test_support|test support]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The throwing `GitHub` interface is gone: `GitHub` is a `typedef` of [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]], and every call site, folded in chain 04, now unwraps an `Either`.

## Do

- `orchestrator/github.dart`: delete the `GitHub` interface; add `typedef GitHub = GitHubRepositoryInterface;` (`ponytail:` until agentctl_commands moves its users); `GhCli` becomes `class GhCli extends GitHubRepository` with today's constructor, calling `super(Workspace(cwd, shell), retry ?? InfraRetry())`, removed in 07-08.
- `RedactingGitHub` (`orchestrator/secrets.dart`) implements `GitHubRepositoryInterface` around an inner one; it redacts what it sends as today and returns the inner `Either`.
- Move `test/_fake_github.dart` to `test/support/fake_github.dart`: `FakeGitHub extends Fake implements GitHubRepositoryInterface`, same recording fields; a scripted failure is `Left(fromThrown(failure))`. Fix its importers; delete the old file.
- `test/github_cli_test.dart` wraps the client in a test-only `ThrowingGitHub` (`test/support/throwing_github.dart`: the same method names, each `.orThrow()`), so its assertions stay. Tests that call a `FakeGitHub` method directly for a value (`restack_test.dart`'s `gh.findPrs(...)`) add `.orThrow()` (D14).

## Don't

- Don't touch a call site: chain 04 already folded them.
- Don't change `Board` (05-06).
