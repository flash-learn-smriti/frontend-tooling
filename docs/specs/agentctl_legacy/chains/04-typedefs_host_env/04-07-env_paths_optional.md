---
id: 04-07
title: "State paths accept a host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14, D24]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/paths.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workflow_git_test.dart test/sdk_manifest_test.dart test/chain/presentation/run/dependencies_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): state paths accept a host environment"
---
# 04-07 · State paths accept a host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`StatePaths` and `resolveFlutterSdk` can be given the environment, keeping today's fallback until their callers pass it (D14).

## Do

- `forTopic`, `history`, `sdkManifest`, `machineLock`: a named `HostEnvironment? host`, passed to `_base`; `forTopic` also takes `FileStore? files`, building `StatePaths(..., files: files ?? const IoFileStore())`.
- `_base(HostEnvironment? host)` reads `XDG_STATE_HOME` from `host?.all ?? Platform.environment`; `_home(Map<String, String> env)` reads `HOME` from it, with today's `HOME is not set` error.
- `resolveFlutterSdk`: a named `HostEnvironment? host`; `AGENT_FLUTTER_SDK` from `(host?.all ?? Platform.environment)`.

## Don't

- Don't make anything required yet (06-06).
- Don't touch the other `files` defaults here (06-06).
