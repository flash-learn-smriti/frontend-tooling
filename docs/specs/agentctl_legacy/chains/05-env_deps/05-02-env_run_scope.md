---
id: 05-02
title: "Dependencies, DepsPhase and PlanAmender get the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/dependencies.dart
  - tool/agentctl/lib/src/chain/presentation/phases/deps_phase.dart
  - tool/agentctl/lib/src/chain/presentation/agents/plan_amender.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/dependencies_test.dart test/chain/presentation/phases/deps_phase_test.dart test/chain/presentation/agents/plan_amender_test.dart test/chain/presentation/phases/phase_registration_test.dart"
forbid: ['\bprint\(', 'GetIt\.instance<HostEnvironment>']
commit: "refactor(agentctl): run-scope deps users take the host environment"
---
# 05-02 · Dependencies, DepsPhase and PlanAmender get the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The run-scope classes that check the SDK or apply deps pass the container's environment (requirement 5).

## Do

- Each class: `required this.host` and `final HostEnvironment host;`.
- `dependencies.dart`: pass `host: host` to `verifySdk`, `sdkChangedDetails` and `deps`; `deps_phase.dart` and `plan_amender.dart`: `DepsApplier(ws, sdk: sdk, host: host)`.
- Regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests: `dependencies_test.dart` passes `MapHostEnvironment(const {'HOME': '/home/t', 'PATH': '/usr/bin:/bin'})` (its SDK-change case needs `HOME`); `deps_phase_test.dart` and `plan_amender_test.dart` pass `MapHostEnvironment(const {'PATH': '/usr/bin:/bin'})`.

## Don't

- Don't resolve `HostEnvironment` with `GetIt.instance` inside these classes.
