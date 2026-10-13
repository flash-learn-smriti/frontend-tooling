---
id: 02-01
title: "Git entities into the workspace domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D7, D23]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/entities/git_entities.dart
  - tool/agentctl/lib/src/git.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/estimates_test.dart test/repo_retry_test.dart test/self_hosting_paths_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): git entities into the workspace domain"
---
# 02-01 · Git entities into the workspace domain

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`Change`, `MergeOutcome` and `isGateIgnored` live in the workspace domain; `Change` is freezed ([[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.34.0` → `0.35.0` (first step of this chain).
- Move `Change` (as a freezed class keeping `Change(status, path)` positional, `isTest`, `isDart` and `toString` `'$status $path'`) and `isGateIgnored` from `lib/src/git.dart`, and `MergeOutcome` from `orchestrator/repo.dart`, into `lib/src/workspace/domain/entities/git_entities.dart`.
- `git.dart` and `repo.dart` `export` what moved, so importers don't change.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't change `Git` or `Repo` behaviour.
- Don't move `Halt` or `CommitScope`.
