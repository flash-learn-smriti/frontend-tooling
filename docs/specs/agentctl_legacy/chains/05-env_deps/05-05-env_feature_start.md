---
id: 05-05
title: "feature-start uses the host environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D8, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
  - tool/agentctl/lib/src/feature/presentation/commands/feature_start_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/lifecycle_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): feature-start uses the host environment"
---
# 05-05 · feature-start uses the host environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`featureStart` builds its `PATH` from the environment its command passes (requirement 5).

## Do

- `feature_start.dart`: `required HostEnvironment host`; `'$sdk/bin:${host['PATH']}'`; drop `dart:io`.
- `feature_start_command.dart`: `final host = GetIt.instance<HostEnvironment>();`, passed to `resolveFlutterSdk` (with `files: ws.files`), `requireSdkUnchanged` and `featureStart`.
- `test/lifecycle_test.dart`: its six `featureStart` calls pass `host: const MapHostEnvironment({'PATH': '/usr/bin:/bin'})`.

## Don't

- Don't touch `markResolved` or the `Workspace` calls (11-02).
