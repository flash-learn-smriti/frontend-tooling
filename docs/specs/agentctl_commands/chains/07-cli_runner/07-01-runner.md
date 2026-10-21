---
id: 07-01
title: "AgentctlCommand, GateCommand, AgentctlRunner"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D9, D10, D11, D12]
read: []
files:
  - tool/agentctl/lib/src/core/cli/agentctl_command.dart
  - tool/agentctl/lib/src/core/cli/agentctl_runner.dart
stubs: |
  // lib/src/core/cli/agentctl_command.dart
  abstract class AgentctlCommand extends Command<int> {
    /// Where JSON lines and text go; the runner sets it.
    StringSink out = stdout;
    /// A progress line on stderr.
    void say(String line) => stderr.writeln(line);
    /// Positional [i] of the parsed arguments, else GateError('$name: missing <$placeholder>\n$usage').
    String arg(int i, String placeholder) => throw UnimplementedError('tdd-stub');
  }
  abstract class GateCommand extends AgentctlCommand {
    Future<GateResult> gate();
    /// The report file's name; the command's name unless a gate names it per step.
    String reportName(GateResult result) => name;
    /// The first positional, or '_'.
    String get reportTopic => throw UnimplementedError('tdd-stub');
    Workspace get workspace => GetIt.instance<Workspace>();
    /// Report file when docs/specs/<reportTopic> exists, one JSON line on [out], ok ? 0 : 1.
    @override
    Future<int> run() => throw UnimplementedError('tdd-stub');
  }
  // lib/src/core/cli/agentctl_runner.dart
  class AgentctlRunner extends CommandRunner<int> {
    /// Adds [commands], each writing to [out] (stdout when null).
    AgentctlRunner(Iterable<AgentctlCommand> commands, {StringSink? out})
        : super('agentctl', 'The deterministic gates and orchestrator of the agent workflow.');  // not a tdd-stub: adds commands and sets their out
    /// The exit code: the command's; 0 for help; 2 with one JSON error line on out for an
    /// unknown command, a UsageException or a GateError.
    Future<int> dispatch(List<String> argv) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/core/cli/agentctl_runner_test.dart
    cases:
      - "an unknown command prints the JSON error 'unknown command \"x\"' and exits 2 (A3)"
      - "a missing positional prints the JSON error '<command>: missing <name>' and exits 2 (A3)"
      - "an unknown flag prints the JSON error naming the option and exits 2 (A5)"
      - "a valued option reads the same given as --x=v and as --x v (A5)"
      - "a gate command prints one JSON line of its result and exits 0 when ok and 1 when not (A4, A9)"
      - "a gate command writes its report only when docs/specs/<topic> exists (A4)"
exemplar: tool/agentctl/test/core/failure_bridge_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/cli/agentctl_runner_test.dart "
forbid: ['\bprint\(', 'mandatory:']
commit: "feat(agentctl): AgentctlCommand, GateCommand and the runner"
---
# 07-01 · AgentctlCommand, GateCommand, AgentctlRunner

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]] · [[specs/agentctl_commands/notes/cli_contract|CLI contract]] · [[specs/agentctl_commands/notes/gate_result|GateResult]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_runner|AgentctlRunner]].

## Goal

The base classes and the runner that every command will go through exist, tested with fake commands, with today's error JSON and exit codes (A3, A4, A5, A9).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.72.0` → `0.73.0` (this chain's only bump).
- `lib/src/core/cli/agentctl_command.dart` and `agentctl_runner.dart` per the stubs and the note, importing `package:args`, `package:get_it`, `dart:io`, `dart:convert` and the legacy `result.dart`, `spec.dart` (`Plan.dirOf`) and `workspace.dart` — no area file. `dispatch`'s error line is `jsonEncode({'gate': <name>, 'ok': false, 'error': <message>})`, the name being `argv.first` for an unknown command, else the command's `name`; an unknown flag's message is `'<command>: ${e.message}\n${e.usage}'`.
- The executable name stays `agentctl`: the generated usage then starts `Usage: agentctl <command> [arguments]`, which `test/agentctl_dispatch_test.dart` matches after 08-06. The generated `init()` already enables several registrations of one type, so later commands can all register as `AgentctlCommand`.
- The test declares its fakes in the test file: a plain `AgentctlCommand` named `fake` with an option `since` whose `run()` calls `arg(0, 'name')` and then writes `since=<value>` to `out` and returns 3 (so `fake` alone is the missing-positional case, `fake x --since=v` and `fake x --since v` both write `since=v` and exit 3), and a `GateCommand` named `gatey` whose `gate()` returns `GateResult('gatey', ok: <field>, summary: 's', data: {'k': 1})` and whose `workspace` is `Workspace('/w', <a fake Shell>, files: MemoryFileStore(...))`. Output goes to a `StringBuffer` passed as `out`.
- Expected lines: `{"gate":"gatey","ok":true,"summary":"s","k":1}` with exit 0 (and `ok: false`, exit 1); with `/w/docs/specs/t/` present and argv `gatey t`, the line carries `"report":".agent/runs/t/gatey.json"` and the store has that file.

## Don't

- Don't register any real command and don't touch `lib/agentctl.dart` (07-02).
- Don't use `mandatory:` options: a missing value keeps today's `missing --<name>=<value>` message.
