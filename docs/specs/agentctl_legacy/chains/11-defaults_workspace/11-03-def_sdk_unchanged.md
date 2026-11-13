---
id: 11-03
title: "requireSdkUnchanged takes files; entry's workspace passes them"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_start_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/sdk_manifest_test.dart test/lock_test.dart test/self_hosting_paths_test.dart test/workflow_git_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the SDK check takes its file store"
---
# 11-03 · requireSdkUnchanged takes files; entry's workspace passes them

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The SDK check uses the caller's store, and the entry's `Workspace` passes `files` (requirement 4).

## Do

- `sdk_manifest.dart`: `requireSdkUnchanged(shell, sdk, {required HostEnvironment host, required FileStore files})`, passing `files` to `verifySdk`.
- `entry.dart`: `Workspace(checkout.root, IoShell(supervisor: supervisor), files: checkout.files)`; `requireSdkUnchanged(..., files: ws.files)`.
- `feature_start_command.dart`: `requireSdkUnchanged(..., files: ws.files)`.

## Don't

- Don't touch `sdkChangedDetails` yet (11-06).
