---
id: 09-04
title: "packageBaselines requires the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
  - tool/agentctl/lib/src/plan/domain/package_baselines.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/domain/package_baselines_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): package baselines require the git port"
---
# 09-04 · packageBaselines requires the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

No raw git call is left in the plan domain (requirement 6).

## Do

- `plan_rules.dart` and `package_baselines.dart`: `git` required; delete the fallback.
- `test/plan/domain/package_baselines_test.dart` passes a `GitRepository` of the fixture (its `InfraRetry` given `clock: const SystemClock()`).

## Don't

- Don't change the `HEAD` fallback.
