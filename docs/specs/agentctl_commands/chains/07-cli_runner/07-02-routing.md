---
id: 07-02
title: "agentctl.dart routes to the runner"
packages: [tool/agentctl]
tdd: refactor
decisions: [D13, D14]
read: []
files:
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/github/domain/repositories/board_for.dart
  - tool/agentctl/lib/src/agents/domain/agent_runner.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart test/core/cli/agentctl_runner_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): agentctl.dart routes registered commands to the runner"
---
# 07-02 · agentctl.dart routes to the runner

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]].

## Goal

`lib/agentctl.dart` hands every command the container knows to `AgentctlRunner` and registers what commands read, so the command steps that follow never edit it (A1, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/github/domain/repositories/board_for.dart`: `typedef BoardFor = BoardRepositoryInterface Function(BoardConfig board);`. `lib/src/agents/domain/agent_runner.dart`: add `typedef AgentRunnerFor = AgentRunner Function({required String worktree, required Map<String, String> baseEnv, required String Function(String) transcriptPath, void Function(String)? log});` (the type of `probeContext`'s `runnerFor`).
- `lib/agentctl.dart`, after `pushRunScope`: register in the run scope `ConfigRepositoryInterface` (`config`), `TrustedRoot` (`root`, only when not null), `RepoFor` (`repoFor`), `BoardFor` (`(b) => BoardRepository(ws, b, retry: retry)`, the strict `retry`) and `AgentRunnerFor` (the `ClaudeCli` factory of the `probe-context` case, which now reads it from there).
- Build the runner right after `configureDependencies(GetIt.instance)` and before `pushRunScope`: `AgentctlRunner(GetIt.instance.isRegistered<AgentctlCommand>() ? GetIt.instance.getAll<AgentctlCommand>(fromAllScopes: true) : const [])` (get_it's `getAll` reads only the current scope and throws when it is empty). After the registrations, when `runner.commands` contains `command`, `return await runner.dispatch(argv)` inside the existing `try` (so `RestartNeeded`, `GateError` and the scope pop behave as today); otherwise the `switch` runs as before.
- No command is registered yet, so every argv still reaches the `switch`; both CLI pin files pass unchanged.

## Don't

- Don't remove or edit a `switch` case other than `probe-context`'s factory, and don't change the no-arguments and `--help` branch.
- Don't register `TrustedRoot` as nullable or with a placeholder.
