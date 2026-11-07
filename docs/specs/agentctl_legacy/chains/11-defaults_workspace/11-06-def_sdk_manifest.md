---
id: 11-06
title: "sdk_manifest requires its file store; Dependencies gets a clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
  - tool/agentctl/lib/src/chain/presentation/run/dependencies.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/sdk_manifest_test.dart test/chain/presentation/run/dependencies_test.dart test/core/di/injection_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the SDK manifest takes its file store"
---
# 11-06 · sdk_manifest requires its file store; Dependencies gets a clock

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/file_store|FileStore]].

## Goal

No default adapter is left in `sdk_manifest.dart` (requirement 4).

## Do

- `sdk_manifest.dart`: `files` required on `sdkManifest`, `flutterVersionOf`, `verifySdk`, and on `sdkChangedDetails`, which passes it to `flutterVersionOf`; drop the import.
- `dependencies.dart`: `required this.clock` (`final Clock clock;`); pass `files: ws.files` to `verifySdk` and `sdkChangedDetails`, `clock: clock` to `deps`.
- Regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests: `sdk_manifest_test.dart` (11 calls) and `dependencies_test.dart`'s construction pass the adapters.

## Don't

- Don't change the manifest's format.
