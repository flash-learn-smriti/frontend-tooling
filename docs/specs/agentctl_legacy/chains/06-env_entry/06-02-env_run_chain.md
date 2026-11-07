---
id: 06-02
title: "runChainCommand takes the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D24, D25]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/chain/presentation/commands/run_chain_command.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_run_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/workflow_git_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run-chain takes the host environment"
---
# 06-02 · runChainCommand takes the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The run-chain entry hands one environment to everything it builds (requirement 5).

## Do

- `entry.dart`: `runChainCommand` and `_runChain` take `required HostEnvironment host`; pass `host:` to `StatePaths.forTopic` (with `files: checkout.files`), `machineLock`, `history`, `resolveFlutterSdk` (with `files: ws.files`), `requireSdkUnchanged`, `sandboxLayout`, `agentBaseEnv`; `env: host.all` to `TrustedRoot.resolve`; `environment: host.all` to both `Repo(...)` and to `SecretSet.load`; `dart:io` shows only `stderr, stdout`.
- `run_chain_command.dart` (last argument) and `feature_run_command.dart`: `host: GetIt.instance<HostEnvironment>()`.
- Tests: `test/lock_test.dart` and `test/self_hosting_paths_test.dart` pass `const MapHostEnvironment({})`; `test/workflow_git_test.dart`'s call without `paths:` passes `MapHostEnvironment({'XDG_STATE_HOME': <its temp dir>})`.

## Don't

- Don't reorder the startup checks.
