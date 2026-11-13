---
id: 06-05
title: "AgentRunner returns Either"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D20]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/claude.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
stubs: |
  // tool/agentctl/lib/src/orchestrator/claude.dart — not a tdd-stub: the signature
  abstract interface class AgentRunner { Future<Either<Failure, AgentOutcome>> run(AgentSpec spec); }
  // ClaudeCli.run: the launch's ProcessException branch is the stub
  //   on ProcessException catch (e) { throw UnimplementedError('tdd-stub'); }
tests:
  - file: tool/agentctl/test/agents/data/claude_cli_test.dart
    cases:
      - "a process that cannot start (its worktree directory is missing) is Left(Failure.process(executable, 127, its error)) (A6)"
      - "a run that exits returns a Right with the stream's outcome"
      - "a run that dies without a result returns a Right with subtype crash"
passes_at_red:
  - "a run that exits returns a Right with the stream's outcome"
  - "a run that dies without a result returns a Right with subtype crash"
exemplar: tool/agentctl/test/agents/data/claude_cli_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agents/data/claude_cli_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): AgentRunner returns Either"
---
# 06-05 · AgentRunner returns Either

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/claude_cli|ClaudeCli]] · [[specs/agentctl_repo/notes/fake_runner|FakeRunner]] · [[specs/agentctl_repo/notes/chain_run|ChainRun]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/test_support|test support]].

## Goal

Launching an agent returns an `Either`; a launch that cannot start is a `Left` ([[specs/agentctl_repo/notes/agent_runner|AgentRunner]]).

## Do

- Red changes the signature, folds the two callers and moves `FakeRunner`, so the passes-at-red cases compile; only the `ProcessException` branch is the stub. `AgentRunner.run` returns `Future<Either<Failure, AgentOutcome>>`; `ClaudeCli.run` returns `Right(outcome)` where it returned the outcome, and `Left(Failure.process(executable, 127, e.message))` for a `ProcessException` from `Process.start` (a missing executable is not one: `setsid` starts and exits 127, a `Right` with subtype `crash` as today).
- `run_chain.dart` and `probe_context.dart` fold with `await runner.run(spec).orThrow()` (D20: a launch failure now halts the unit with that text).
- Move `FakeRunner` from `test/run_chain_test.dart` to `test/support/fake_runner.dart` (`extends Fake implements AgentRunner`, same handler API, returns `Right`); fix its importers. Add `MockAgentRunner` to `test/support/mocks.dart`.
- Tests launch a script as `executable`, copying the `ClaudeCli watchdog` group of `test/supervision_test.dart`; that file's `await cli(...).run(spec)` calls add `.orThrow()` (receiver change only, D14).

## Don't

- Don't move `ClaudeCli` yet (06-06).
- Don't change the watchdog.
