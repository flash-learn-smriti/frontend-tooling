---
id: 07-04
title: "polish, check, quick"
packages: [tool/agentctl]
tdd: refactor
decisions: [D12, D14, D15, D17]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/commands/polish_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/check_command.dart
  - tool/agentctl/lib/src/gates/presentation/commands/quick_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'mandatory:']
commit: "refactor(agentctl): polish, check and quick as commands"
---
# 07-04 · polish, check, quick

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/command_move|command move]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]] · [[specs/agentctl_commands/notes/gate_command|GateCommand]] · [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]].

## Goal

`polish`, `check` and `quick` are `GateCommand` classes the runner dispatches (A1, A3, A9).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `PolishCommand`: flags `verify`, `then-verify`; `gate()` returns `polishVerify(ctx)` when `verify`, else `polish(ctx, thenVerify: argResults!.flag('then-verify'))`; `reportName(result)` is `'${arg(1, 'step')}-${result.gate}'`.
- `CheckCommand`: option `config`; `gate()` returns `check(ctx, configFiles: GetIt.instance<ConfigFiles>(), configPath: argResults!.option('config'), selfHosting: Platform.environment['AGENT_SELF_HOSTING'] == '1')`; `reportName` `'${arg(1, 'step')}-check'`.
- `QuickCommand`: options `since`, `require-new-test`, `allow-removed`; a missing `since` throws `GateError('quick: missing --since=<value>\n$usage')` (pinned by `test/agentctl_dispatch_test.dart`); `allowRemoved` is `readAllowRemoved(allow, files: ws.files)` when given, else `const {}`.
- Each `@Injectable(as: AgentctlCommand)`; commit the regenerated `injection.config.dart`.

## Don't

- Don't edit `lib/agentctl.dart`, `check_gate.dart` or `quick_gate.dart`.
