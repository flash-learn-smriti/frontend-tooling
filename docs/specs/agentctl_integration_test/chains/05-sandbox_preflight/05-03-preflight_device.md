---
id: 05-03
title: Preflight warms and checks a chain with device steps
packages: [tool/agentctl]
tdd: strict
decisions: [D8]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/device_tools.dart
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
stubs: |
  // lib/src/workspace/domain/device_tools.dart
  Future<void> requireDeviceTools(Workspace ws, String sdk) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_device_test.dart
    cases:
      - "a chain with an integration step seeds native assets from the main checkout (A17)"
      - "a missing Xvfb stops preflight naming mise run setup:system (A17)"
      - "missing linux-x64 engine artifacts stop preflight naming flutter precache --linux (A17)"
      - "a chain without device steps checks neither and seeds nothing (A17)"
passes_at_red: ["a chain without device steps checks neither and seeds nothing (A17)"]
exemplar: tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/run/preflight_device_test.dart test/chain/presentation/run/preflight_guards_test.dart"
forbid: ['\bprint\(', 'InfraFailure\(']
commit: "feat(agentctl): preflight checks the device toolchain"
---
# 05-03 · Preflight device

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]] · [[specs/agentctl_integration_test/notes/gate_error|GateError]].

## Goal

A chain that runs device tests starts warm or stops with the fix ([[specs/agentctl_integration_test/notes/a17_preflight|A17]], [[specs/agentctl_integration_test/notes/d8_warm_state|D8]]).

## Do

- `device_tools.dart` `requireDeviceTools`: Xvfb must be in one of the gate sandbox's `PATH` directories
  (`/usr/local/bin`, `/usr/bin`, `/bin`), checked with `ws.files.exists` as `toolsOffSandboxPath` checks tools; then
  `<sdk>/bin/cache/artifacts/engine/linux-x64` must exist. Each miss throws a `GateError` (as `requireTools` does):
  `device toolchain: Xvfb is not installed: mise run setup:system` or
  `device toolchain: linux-x64 engine artifacts are missing: flutter precache --linux`.
- `preflight.dart`: after `chain` is known, when any of `chain.steps` has a test file with `isIntegrationTest`, call
  `seedNativeAssets(ws, git)` then `requireDeviceTools(ws, sdk)` (`sdk` comes from `RunAccess`). The file is near the
  400-line cap; keep the addition to a few lines.
- Tests follow the exemplar's `PreflightUnit` fixture (it seeds `packages/demo`): chain 01's step lists
  `packages/demo/integration_test/a_test.dart` with at most 4 cases, and the store holds
  `/w/packages/demo/linux/CMakeLists.txt` so plan-check passes; `/usr/bin/Xvfb` and the artifacts dir are present or
  absent per case. Assert the `GateError` text, and the seeded cache path for the first case.

## Don't

- Don't add the checks to `requireTools` (every run would need Xvfb).
- Don't run `flutter precache` or install anything from preflight.
