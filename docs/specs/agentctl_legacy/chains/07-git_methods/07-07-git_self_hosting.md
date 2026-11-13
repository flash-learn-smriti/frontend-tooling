---
id: 07-07
title: "selfHostingAtHead reads through the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/spec.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_config.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/self_hosting_test.dart test/lifecycle_test.dart test/trusted_root_test.dart test/import_order_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): self hosting at HEAD through the git port"
---
# 07-07 · selfHostingAtHead reads through the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The committed `self_hosting` flag is read with `showFile` (A10).

## Do

- `spec.dart`: `selfHostingAtHead(GitRepositoryInterface git, String topic)` uses `git.showFile('HEAD', '${Plan.dirOf(topic)}/requirements.md')`; a `null` or a Left is `false`.
- `run_config.dart` passes `gitFor(ws)`.
- `entry.dart`: one `final git = GitRepository(ws, InfraRetry());` passed to `selfHostingAtHead` and reused by the `Repo` it builds for `protectedChanges`.
- Tests: `self_hosting_test.dart` and `lifecycle_test.dart` pass a `GitRepository` of the fixture (its `InfraRetry` given `clock: const SystemClock()`).

## Don't

- Don't read the working tree's requirements: `HEAD` only.
