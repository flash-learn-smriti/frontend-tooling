---
id: 07-06
title: "InfraRetry and StatusFile on Clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D16]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/retry.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/status.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/feature_finish_test.dart test/publish_plan_test.dart test/repo_retry_test.dart test/secrets_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(', 'Future<void>\.delayed']
commit: "refactor(agentctl): retry and status file on Clock"
---
# 07-06 · InfraRetry and StatusFile on Clock

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/clock|Clock]] · [[specs/agentctl_repo/notes/infra_retry|InfraRetry]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Retries and the status file read time from [[specs/agentctl_repo/notes/clock|Clock]].

## Do

- `InfraRetry({Clock clock = const SystemClock(), budget, log, record})` replaces its `sleep`/`now` parameters; `StatusFile` takes `{Clock clock = const SystemClock()}` instead of `now` (D16). No `lib/` caller passes either today but `ChainRun`, which stopped in 07-04/07-05.
- Tests that passed `sleep:`/`now:` pass a `FunctionClock` from `test/support/` built from the same functions (setup only).

## Don't

- Don't change `retryInfra`, its delays or its budget.
