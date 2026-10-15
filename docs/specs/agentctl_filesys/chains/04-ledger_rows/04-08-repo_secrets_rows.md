---
id: 04-08
title: "Reverted and redacted rows"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/orchestrator/secrets.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/repo_retry_test.dart test/secrets_test.dart test/structure_test.dart"
forbid: ['\bprint\(', 'ledger\.append\(', '_ledger\.append\(']
commit: "refactor(agentctl): repo and secrets record LedgerRows"
---
# 04-08 · Reverted and redacted rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The last two writers outside `ChainRun` record typed rows; no `lib/` file calls `Ledger.append` any more.

## Do

- `Repo({..., void Function(LedgerRow row)? record})`; `_revertDrift` records `LedgerRow.reverted(paths: drift.toList())`.
- `RedactingGitHub` (secrets.dart): `_ledger.record(LedgerRow.redacted(where: where, names: names.toList()))`.
- `entry.dart`: `record: ledger.record` for the `Repo`.
- After this step `grep -rn 'ledger.append\|_ledger.append' tool/agentctl/lib` is empty; tests passing `record:` lambdas or `record: ledger.append` to `Repo` (`run_chain_test.dart`, `workflow_git_test.dart`, `_fixture.dart` if it does) collect rows or pass `ledger.record` (setup/receiver changes only).

## Don't

- Don't change the order of `names` or `paths` in the rows.
