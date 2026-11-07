---
id: 06-01
title: "topicRoot requires an environment; Repo accepts one"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.6
decisions: [D8, D25]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/run_config.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): topicRoot and Repo take the environment"
---
# 06-01 · topicRoot requires an environment; Repo accepts one

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The entry passes the environment to `topicRoot` and to the `Repo` it registers (requirement 5).

## Do

- `run_config.dart`: `topicRoot`'s `env` becomes `required Map<String, String> env`; drop `dart:io` and the "[env] is for tests" line.
- `lib/agentctl.dart`: `final host = GetIt.instance<HostEnvironment>();` after `configureDependencies`; `topicRoot(..., env: host.all)`; the registered `Repo(...)` gets `environment: host.all`.
- `repo.dart`: `this.environment` with `final Map<String, String>? environment;`; its `SecretSet.load(ws)` passes `environment: environment`.

## Don't

- Don't make `Repo.environment` required yet (06-03).
