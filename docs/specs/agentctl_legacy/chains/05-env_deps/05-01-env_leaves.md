---
id: 05-01
title: "SDK checks, deps and DepsApplier accept a host environment"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.5
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
  - tool/agentctl/lib/src/commands/deps.dart
  - tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/chain/presentation/run/deps_applier_test.dart test/sdk_manifest_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): SDK checks and deps accept a host environment"
---
# 05-01 · SDK checks, deps and DepsApplier accept a host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The leaves that build a `PATH` or a manifest path can be given the environment (D14).

## Do

- `sdk_manifest.dart`: `verifySdk`, `sdkChangedDetails` and `requireSdkUnchanged` take a named `HostEnvironment? host` and pass it on to `StatePaths.sdkManifest`.
- `deps.dart`: `deps` takes `HostEnvironment? host`; the `PATH` it builds reads `(host?.all ?? Platform.environment)['PATH']`.
- `deps_applier.dart`: `DepsApplier(this.ws, {this.sdk, this.host})` with `final HostEnvironment? host;`, the same `PATH` read.

## Don't

- Don't make `host` required yet (05-04, 06-06).
