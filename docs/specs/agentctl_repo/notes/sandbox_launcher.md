---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# SandboxLauncher

Runs a command inside the gate sandbox: `abstract interface class SandboxLauncher {
Future<ProcResult> run(List<String> command, {required String cwd, required Map<String, String>
env, Duration? timeout}); }`.

Where it lives: `tool/agentctl/lib/src/gates/domain/sandbox_launcher.dart`; `RunShLauncher` in
`tool/agentctl/lib/src/gates/data/run_sh_launcher.dart`.

## Facts

- `RunShLauncher(Shell shell, StatePaths paths)`, `@Injectable(as: SandboxLauncher)`, runs
  `bash <paths.runSh> <command…>` through `shell.runWithEnv` with the given cwd, env and
  timeout. The exit code is data, as with `Shell` (D15): a gate's exit 1 and the 124 timeout
  come back as the `ProcResult`.
- Users: `SandboxedGates.run` (`bash run.sh <bin> <args>`) and `requireGateSandbox`
  (`flutter --version`), given one `RunShLauncher` that `_runChain` builds once `paths` exists
  (07-02, before the run scope); `agentctlCodegen` (`dart run build_runner build -d`) through
  `ChainRun` (07-03).

## Decisions

D15.
