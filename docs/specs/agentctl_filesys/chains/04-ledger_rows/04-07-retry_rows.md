---
id: 04-07
title: "Retry rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/retry.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/retry_test.dart test/orchestrator/retry_either_test.dart test/repo_retry_test.dart test/lock_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): retry records a LedgerRow"
---
# 04-07 · Retry rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`InfraRetry`'s `record` callback carries a typed row.

## Do

- `InfraRetry({..., void Function(LedgerRow row)? record})`; `onRetried` calls `record?.call(LedgerRow.retry(what: what, attempts: attempts, seconds: waited.inSeconds))`.
- `entry.dart`: `record: ledger.record` where the `InfraRetry` is built (the `Repo` wiring on the line below changes in 04-08 — leave it compiling by keeping `Repo`'s own callback type until then).
- Tests that pass a `record:` lambda or `record: ledger.append` (`retry_test.dart`, `repo_retry_test.dart`, `run_chain_test.dart` around its `InfraRetry` setup, `github_cli_test.dart`, `workflow_git_test.dart`) collect `LedgerRow`s or pass `ledger.record` instead; matchers on the recorded values may read `row.toJson()` (receiver change only).

## Don't

- Don't change the retry delays, budget or display attempts.
