---
id: 05-05
title: "AgentctlConfig entity and parser"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D28]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/agentctl_config.dart
  - tool/agentctl/lib/src/config.dart
stubs: |
  // tool/agentctl/lib/src/chain/domain/entities/agentctl_config.dart — freezed; config.dart exports it
  @freezed abstract class AgentctlConfig with _$AgentctlConfig {
    const AgentctlConfig._();
    const factory AgentctlConfig({required BoardConfig board, required int stepsPerDay}) = _AgentctlConfig;
    static AgentctlConfig? load(Workspace ws, {ConfigReader? read}) => throw UnimplementedError('tdd-stub'); // shim; null without a file
  }
  /// The whole config.yaml root → the board config and steps_per_day; every key required.
  Either<Failure, AgentctlConfig> parseAgentctlConfig(Object? root) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/domain/entities/agentctl_config_test.dart
    cases:
      - "parseAgentctlConfig of the committed config.yaml gives owner Shakleen, number 8, six fields, six statuses, steps_per_day 10 (A11)"
      - "a missing board.owner fails with 'tool/agentctl/config.yaml: missing board.owner' (A11)"
      - "a missing board.statuses.in_review and a missing steps_per_day fail naming the dotted key (A11)"
      - "AgentctlConfig.load is null without a file and parses through the shim with one (A11)"
passes_at_red: []
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/agentctl_config_test.dart test/config_test.dart"
forbid: ['\bprint\(', 'throw GateError']
commit: "feat(agentctl): AgentctlConfig entity and parser"
---
# 05-05 · AgentctlConfig entity and parser

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/agentctl_config|AgentctlConfig]] · [[specs/agentctl_filesys/notes/board_config|BoardConfig]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/config_reader|ConfigReader]].

## Goal

The board section is parsed into freezed entities by a pure function with today's `missing` texts (A11).

## Do

- `agentctl_config.dart` per `stubs:`; `parseAgentctlConfig` is today's `AgentctlConfig.load` from the parsed root on, `at(dotted)` returning `Left(Failure.parse('tool/agentctl/config.yaml', 'missing $dotted'))` (use a local sentinel or an `Either` chain; the first missing key wins as today). Generated part committed.
- The `load` shim: `configText`, null when absent, `loadYaml`, `parseAgentctlConfig(root).orThrow()`.
- `config.dart`: delete `AgentctlConfig`; export the entity file. The committed `tool/agentctl/config.yaml` is read in the test with a relative path from the package root (`File('config.yaml')`), as tests under `tool/agentctl` run from there.

## Don't

- Don't add the `export` to `config.dart` while it still declares the class (an export conflict): the test-writer imports the entity file directly at red, and the implementer deletes the old class and adds the export in the same green edit.

- Don't turn a wrong type (`board.number: x`) into a planned text: it is a `TypeError` today and stays one.
