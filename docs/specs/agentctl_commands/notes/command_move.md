---
tags:
  - spec-note
topic: agentctl_commands
kind: rule
---
# Command move

How one `switch` case of `lib/agentctl.dart` becomes a command class in a `tdd: refactor`
step. The class, file, positionals, flags and report name are its row of
[[specs/agentctl_commands/notes/commands|commands]]; the base classes are
[[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Facts

- The class is `@Injectable(as: AgentctlCommand)` with no constructor parameters; `name` is the
  command, `description` its line of today's `usage` text; the constructor declares the flags
  (`argParser.addFlag(n, negatable: false)`) and options (`argParser.addOption(n)`) of the row.
- The body of `gate()` (a `GateCommand`) or `run()` (an `AgentctlCommand`) is the case's body
  with these replacements only: `arg(i, n)` stays `arg(i, n)`; `args` is `argResults!.rest`;
  `flags.contains('--n')` is `argResults!.flag('n')`; `optionalFlag('n')` is
  `argResults!.option('n')`; `flag('n')` is `argResults!.option('n') ?? (throw
  GateError('$name: missing --n=<value>\n$usage'))`; `say` stays `say`; `stdout.writeln` is
  `out.writeln`; `result = X` is `return X`.
- The setup's values come from the container, as listed in the AgentctlCommand note: `ws`,
  `clock` and `now` (`clock.now()`), `git()`, `gh()`, `config`, `root`/`read`, `repoFor`,
  `BoardRepository(ws, c.board, retry: retry)` → `boardFor(c.board)`, the `ClaudeCli` factory →
  `AgentRunnerFor`, `const IoProcessControl(SystemClock())` → `GetIt.instance<ProcessControl>()`.
- A step gate overrides `reportName` with the case's `name = …` expression; a command whose
  case set no `name` keeps the default.
- Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `lib/agentctl.dart` is not edited: the runner now answers the command, and its case stays in
  the `switch`, unreachable, until 08-06 deletes the `switch`.
- Self-check: `dart run tool/agentctl/bin/agentctl.dart <command> --help` lists exactly the
  row's flags and options (plus `--help`).

## Decisions

D12, D14, D15
