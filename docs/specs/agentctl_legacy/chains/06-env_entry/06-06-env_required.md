---
id: 06-06
title: "State paths, SDK checks and agent env require the environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14, D24]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/paths.dart
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/sdk_manifest_test.dart test/orchestrator_units_test.dart test/orchestrator/fs_failures_test.dart test/trusted_root_test.dart test/supervision_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): state paths and agent env require the environment"
---
# 06-06 · State paths, SDK checks and agent env require the environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No `Platform.environment` read and no `IoFileStore` default is left in these files (requirements 4, 5).

## Do

- `paths.dart`: `StatePaths(this.dir, {required this.files})`; `forTopic(topic, {required HostEnvironment host, required FileStore files})`; `history`, `sdkManifest`, `machineLock` take `{required HostEnvironment host}`; `_base` and `_home` read `host`; `resolveFlutterSdk(shell, {required HostEnvironment host, required FileStore files})`; `flutterSdkProblem(root, {required FileStore files})`; `dart:io` shows only `pid`; drop the `io_file_store.dart` import.
- `sdk_manifest.dart`: `host` required on `verifySdk`, `sdkChangedDetails`, `requireSdkUnchanged`.
- `agent_env.dart`: `host` required on `agentBaseEnv` and `sandboxLayout`, read as `host.all`, `host['PATH']`, `host['HOME']!`; drop `dart:io`.
- Tests: the `StatePaths(` constructions without `files:` (about 23 in 17 files, `e2e/` included) pass `files: const IoFileStore()`; `flutterSdkProblem` (5) the same; `verifySdk` (8, `sdk_manifest_test.dart`) `host: const MapHostEnvironment({})`.

## Don't

- Don't touch `sdk_manifest.dart`'s `files` defaults (11-03, 11-06).
