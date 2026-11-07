---
id: 05-04
title: "deps and DepsApplier require the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D14]
read: []
files:
  - tool/agentctl/lib/src/commands/deps.dart
  - tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/chain/presentation/run/deps_applier_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): deps requires the host environment"
---
# 05-04 · deps and DepsApplier require the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No fallback to the process environment is left in `deps` or `DepsApplier` (requirement 5).

## Do

- `deps.dart`: `required HostEnvironment host`; `'$sdk/bin:${host['PATH']}'`; drop `dart:io`'s `Platform`.
- `deps_applier.dart`: `DepsApplier(this.ws, {required this.host, this.sdk})`, `final HostEnvironment host;`, `host['PATH']`; drop `dart:io`.
- Tests: `test/deps_test.dart`'s three `deps` calls and `test/chain/presentation/run/deps_applier_test.dart`'s six constructions pass `MapHostEnvironment(const {'PATH': '/usr/bin:/bin'})`.

## Don't

- Don't change the `PATH` order: the SDK's `bin` first.
