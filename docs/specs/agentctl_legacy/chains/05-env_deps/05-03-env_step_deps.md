---
id: 05-03
title: "step-deps and deps pass the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D23]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/step_deps.dart
  - tool/agentctl/lib/src/chain/presentation/commands/step_deps_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/deps_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/step_deps_test.dart test/deps_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): step-deps and deps pass the host environment"
---
# 05-03 · step-deps and deps pass the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Every caller of `deps` and `DepsApplier` passes the environment (requirement 5).

## Do

- `step_deps.dart`: `stepDeps` takes `required HostEnvironment host` and passes it to `DepsApplier` and `deps`.
- `step_deps_command.dart`: `host: GetIt.instance<HostEnvironment>()`.
- `deps_command.dart`: one `final host = GetIt.instance<HostEnvironment>();`, passed as `host:` and read for `selfHosting: host['AGENT_SELF_HOSTING'] == '1'`; drop `dart:io`.
- `test/chain/presentation/step_deps_test.dart`: its `stepDeps` call passes `host: const MapHostEnvironment({'PATH': '/usr/bin:/bin'})`.

## Don't

- Don't change the deps gate's JSON.
