---
id: 08-07
title: "Pin every command's options"
packages: [tool/agentctl]
tdd: characterize
decisions: [D15, D30]
read: []
files: []
tests:
  - file: tool/agentctl/test/core/cli/command_table_test.dart
    cases:
      - "the container registers exactly the 31 commands of the CLI (A2)"
      - "the step gates declare today's flags and options (A5)"
      - "chain-gate, quick, bench, t, gen, deps, docs-check and motion-check declare today's flags and options (A5)"
      - "the plan, reporting and agents commands declare today's flags and options (A5)"
      - "the feature commands and run-chain declare today's flags and options (A5)"
      - "lib/agentctl.dart dispatches through the runner, with no switch over command names (A11)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/cli/command_table_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin every command's name and options"
---
# 08-07 · Pin every command's options

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/commands|commands]] · [[specs/agentctl_commands/notes/cli_contract|CLI contract]].

## Goal

The names and declared options of all 31 commands are pinned against the commands note, so a flag lost in a move fails a test instead of a later chain (A2, A5).

## Do

- `test/core/cli/command_table_test.dart`: `configureDependencies(GetIt.asNewInstance())`, then `getAll<AgentctlCommand>()`.
- Names: the set of `name`s equals the 31 commands of the note.
- Options: for each command, `argParser.options.keys.toSet()` equals its row's flags and options plus `help`, and each flag (`isFlag`) or option is of the row's kind: `red` {`fix`}; `green`, `snap` {}; `polish` {`verify`, `then-verify`}; `check` {`config`}; `chain-gate` {`base`, `no-cache`}; `quick` {`since`, `require-new-test`, `allow-removed`}; `bench` {`write-baseline`}; `t`, `gen`, `deps`, `docs-check`, `motion-check`, `plan-check`, `new-spec`, `progress`, `status`, `estimates`, `sandbox-settings`, `publish-plan`, `gh-sync`, `restack`, `publish-milestone`, `env-check`, `dev-env` {}; `probe-context` {`role`, `model`}; `run-chain` {`retry`, `override`, `reason`}; `feature-run` {`retry`}; `feature-start` {`force`, `self-hosting`}; `rollback`, `feature-finish` {`yes`}.
- Switch: `File('lib/agentctl.dart').readAsStringSync()` contains `AgentctlRunner(` and matches no `RegExp(r'\bswitch\s*\(\s*command\b')` and no `case 'run-chain'`.
- Every case passes against the code as 08-06 left it; a failure halts the chain for a human fix.

## Don't

- No `lib/` file and no pubspec change.
