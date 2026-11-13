---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# AgentctlCommand

The base of every agentctl subcommand, and how `lib/agentctl.dart` feeds the commands what
they read. Its gate variant is [[specs/agentctl_commands/notes/gate_command|GateCommand]];
the dispatcher is [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]].

Where it lives: `lib/src/core/cli/agentctl_command.dart`, from 07-01. It imports
`package:args`, `core/` and legacy files only (`result.dart`, `spec.dart`, `workspace.dart`),
never an area.

## Facts

- `AgentctlCommand extends Command<int>`: `out` (the `StringSink` JSON lines go to; the
  runner sets it, `stdout` in production), `say(line)` (stderr), and `arg(i, placeholder)` —
  positional `i` of `argResults!.rest`, else `throw GateError('$name: missing
  <$placeholder>\n$usage')`.
- Each command is one class in `lib/src/<area>/presentation/commands/<name>_command.dart`,
  `@Injectable(as: AgentctlCommand)` in the root scope, with no constructor parameters. In
  `run()` it reads what today's `switch` case read from the container:
  `GetIt.instance<Workspace>()`, `<Clock>()` (for `now`), `<GitRepositoryInterface>()`,
  `<GitHubRepositoryInterface>()`, `<ConfigRepositoryInterface>()`, `<TrustedRoot>()`,
  `<RepoFor>()`, `<BoardFor>()`, `<AgentRunnerFor>()`, `<ProcessControl>()`, `<ConfigFiles>()`.
- `lib/agentctl.dart` stays the composition point. From 07-02 it builds the runner right after
  `configureDependencies`, before `pushRunScope`, from
  `getAll<AgentctlCommand>(fromAllScopes: true)` guarded by `isRegistered` (`getAll` throws on
  an empty scope), runs today's setup, and registers in the run scope: `ConfigRepositoryInterface` (the setup's `config`),
  `TrustedRoot` (when a topic command resolved one), `RepoFor` (`repoFor`), `BoardFor`
  (`(b) => BoardRepository(ws, b, retry: retry)` with the strict `retry`) and
  `AgentRunnerFor` (today's `ClaudeCli` factory of `probe-context`). A command the runner
  knows goes to `runner.dispatch(argv)` inside today's `try` (so `RestartNeeded`, `GateError`
  and the scope pop are handled as today); any other goes to the `switch`. Command steps never
  edit `agentctl.dart`: a migrated case is unreachable until 08-06 deletes the `switch`.
- `BoardFor` is `typedef BoardFor = BoardRepositoryInterface Function(BoardConfig board)` in
  `lib/src/github/domain/repositories/board_for.dart`; `AgentRunnerFor` is the type of
  `probeContext`'s `runnerFor` parameter, a typedef in `lib/src/agents/domain/agent_runner.dart`;
  `RepoFor` is in `lib/src/feature/domain/local_env.dart` (06-01). All from 07-02.
- A command needing `config.board()` calls `GetIt.instance<ConfigRepositoryInterface>()
  .board().orThrow()` where today's case did, then `boardFor(c.board)` when it is not null.
- Today's private helpers are inlined where used: `_lockTopic(t)` is
  `RunLock.acquire(StatePaths.forTopic(t).runLock)`; `_int(s)` is
  `int.tryParse(s) ?? (throw GateError('"$s" is not a chain number'))`; `step()` is
  `StepContext.load(ws, arg(0, 'topic'), arg(1, 'step'), git: GetIt.instance<GitRepositoryInterface>())`.

## Decisions

D11, D12, D13, D14
