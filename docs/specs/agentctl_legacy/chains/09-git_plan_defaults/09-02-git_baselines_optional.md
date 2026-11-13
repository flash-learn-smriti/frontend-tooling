---
id: 09-02
title: "packageBaselines accepts the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/package_baselines.dart
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
  - tool/agentctl/lib/src/plan/presentation/plan_check.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/domain/package_baselines_test.dart test/plan/presentation/plan_check_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): package baselines accept the git port"
---
# 09-02 · packageBaselines accepts the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Package baselines come from `mergeBase` and `showFile` when a port is given (D14).

## Do

- `package_baselines.dart`: `GitRepositoryInterface? git`; with one, the base is `mergeBase('HEAD', 'origin/dev')` (a Left or an empty answer gives `HEAD`) and each pubspec `showFile(base, …)` (null skips); without one, today's calls.
- `plan_rules.dart`: `planIssuesAtBase` forwards an optional `git`; `plan_check.dart` passes its own.

## Don't

- Don't make it required yet (09-04).
