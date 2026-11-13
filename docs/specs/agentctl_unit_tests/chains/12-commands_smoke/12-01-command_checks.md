---
id: 12-01
title: "Command argument checks"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.11
decisions: [D2, D5, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/commands/run_chain_command_test.dart
    cases:
      - "run-chain topic x exits 2 with '\"x\" is not a chain number' (A18)"
      - "run-chain with --override and no --reason exits 2 with 'run-chain: missing --reason=<value>' (A18)"
      - "run-chain without a chain exits 2 with 'run-chain: missing <chain>' (A18)"
  - file: tool/agentctl/test/gates/presentation/commands/chain_gate_command_test.dart
    cases:
      - "chain-gate without --base exits 2 with 'chain-gate: missing --base=<value>' (A18)"
  - file: tool/agentctl/test/plan/presentation/commands/progress_command_test.dart
    cases:
      - "progress topic x exits 2 with '\"x\" is not a chain number' (A18)"
  - file: tool/agentctl/test/feature/presentation/commands/publish_milestone_command_test.dart
    cases:
      - "publish-milestone with no board config exits 2 naming tool/agentctl/config.yaml (A18)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/commands/run_chain_command_test.dart test/gates/presentation/commands/chain_gate_command_test.dart test/plan/presentation/commands/progress_command_test.dart test/feature/presentation/commands/publish_milestone_command_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the commands' argument checks"
---
# 12-01 · Command argument checks

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The argument checks of the commands that hold logic are pinned in-process, without compiling
the binary (A18).

## Do

- Each file dispatches the command in-process as `test/core/cli/agentctl_runner_test.dart` does
  (AgentctlRunner with the command and a `StringBuffer` for output), and asserts the exit code
  and the JSON error line's `error` (first line).
- Commands resolve through the global `GetIt.instance`: register what the command reads before
  it fails — a `Workspace('/w', RecordingShell(), files: MemoryFileStore())` for all; for
  progress also a MockGitRepositoryInterface and a `FakeClock`; for publish-milestone a
  `ConfigRepositoryInterface` whose `board()` is `Right(null)` (or a real `ConfigRepository` over
  the memory store with no config file). `tearDown(GetIt.instance.reset)`.
- chain-gate resolves `GitRepositoryInterface` before it checks `--base`: register a
  MockGitRepositoryInterface for it too. publish-milestone's `requireTools` looks for
  `/usr/bin/bash`, `/usr/bin/git` and `/usr/bin/just` in the file store: seed them (empty files);
  the RecordingShell's default success answers `command -v` and `gh auth status`.
- Construct each command directly (`RunChainCommand()`, `ChainGateCommand()`,
  `ProgressCommand()`, `PublishMilestoneCommand()`).
- Every case passes on today's code; read each command file for its exact text.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.
- Don't drive run-chain past its checks: its happy path takes real locks and git (D5).
