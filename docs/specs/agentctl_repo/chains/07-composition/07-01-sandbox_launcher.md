---
id: 07-01
title: "SandboxLauncher"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D11, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/sandbox_launcher.dart
  - tool/agentctl/lib/src/gates/data/run_sh_launcher.dart
stubs: |
  // tool/agentctl/lib/src/gates/domain/sandbox_launcher.dart
  abstract interface class SandboxLauncher {
    Future<ProcResult> run(List<String> command, {required String cwd,
        required Map<String, String> env, Duration? timeout});
  }
  // tool/agentctl/lib/src/gates/data/run_sh_launcher.dart
  @Injectable(as: SandboxLauncher)
  class RunShLauncher implements SandboxLauncher {
    RunShLauncher(this.shell, this.paths);
    final Shell shell;
    final StatePaths paths;
    @override Future<ProcResult> run(List<String> command, {required String cwd,
        required Map<String, String> env, Duration? timeout}) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/gates/data/run_sh_launcher_test.dart
    cases:
      - "runs bash with run.sh and the command from the given cwd (A11)"
      - "passes the env and the timeout through (A11)"
      - "returns a non-zero exit code as data (A11)"
      - "returns the shell's 124 timeout result as it is (A11)"
      - "the container resolves SandboxLauncher to a RunShLauncher in a run scope with paths (A7)"
passes_at_red:
  - "the container resolves SandboxLauncher to a RunShLauncher in a run scope with paths (A7)"
exemplar: tool/agentctl/test/repo_retry_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/gates/data/run_sh_launcher_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): SandboxLauncher"
---
# 07-01 · SandboxLauncher

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]] · [[specs/agentctl_repo/notes/run_scope|run scope]] · [[specs/agentctl_repo/notes/test_support|test support]].

## Goal

Running a command in the gate sandbox has one seam ([[specs/agentctl_repo/notes/sandbox_launcher|SandboxLauncher]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.39.0` → `0.40.0` (first step of this chain).
- `RunShLauncher.run` is `shell.runWithEnv('bash', [paths.runSh, ...command], cwd: cwd, env: env, timeout: timeout)`.
- Add `MockSandboxLauncher` to `test/support/mocks.dart`; tests use `RecordingShell`.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't return an `Either`: the exit code is data (D15).
- Don't rewire the callers yet (07-02, 07-03).
