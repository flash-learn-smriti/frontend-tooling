---
id: 05-02
title: "Budgets entity and parser"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D28]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/budgets.dart
  - tool/agentctl/lib/src/config.dart
stubs: |
  // tool/agentctl/lib/src/chain/domain/entities/budgets.dart — freezed; config.dart exports it
  @freezed abstract class Budgets with _$Budgets {
    const Budgets._();
    const factory Budgets({@Default(500000) int runTokens, @Default(1500000) int phaseTokens, @Default(30) int maxTurns, @Default(2) int attemptsPerRung, @Default(2) int overruns, @Default(2) int disputesPerStep, @Default(15000) int briefTokens, @Default('append') String systemPrompt, @Default(15) int agentIdleMinutes, @Default(45) int agentMaxMinutes, @Default(15) int stepGateMinutes, @Default(45) int workspaceGateMinutes, @Default(30) int infraRetryMinutes, @Default(5) int resumeWithinMinutes, @Default(8) int lessonsMax, @Default(3) int stuckAfter, @Default(8) int skepticBatch, @Default(2) int reviewMaxRung}) = _Budgets;
    static const workspaceGates = {'chain-gate', 'bench'};
    Duration get agentIdle => throw UnimplementedError('tdd-stub'); // agentMax, infraRetry, resumeWithin alike
    Duration gateTimeout(String name) => throw UnimplementedError('tdd-stub');
    static Budgets load(Workspace ws, {ConfigReader? read}) => throw UnimplementedError('tdd-stub'); // shim: reads the text as today, parseBudgets(...).orThrow()
  }
  /// The `budgets:` node of config.yaml (null: defaults) → Budgets, or Failure.parse with today's reasons.
  Either<Failure, Budgets> parseBudgets(Object? node) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/domain/entities/budgets_test.dart
    cases:
      - "parseBudgets of null is the defaults and of config.yaml's budgets map is today's values (A11)"
      - "a budgets node that is not a map fails with 'tool/agentctl/config.yaml: budgets is not a map' (A11)"
      - "a key that is not a positive int fails naming the key word for word (A11)"
      - "system_prompt other than append or replace fails word for word (A11)"
      - "gateTimeout picks workspace minutes for chain-gate and bench, step minutes otherwise (A11)"
      - "Budgets.load reads the worktree file through the shim and returns defaults without one (A11)"
passes_at_red: []
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/budgets_test.dart test/config_test.dart"
forbid: ['\bprint\(', 'throw GateError']
commit: "feat(agentctl): Budgets entity and parser"
---
# 05-02 · Budgets entity and parser

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/gate_error|GateError]] · [[specs/agentctl_filesys/notes/config_reader|ConfigReader]].

## Goal

`Budgets` is a freezed entity with a pure parser whose failures carry today's texts (A11).

## Do

- `budgets.dart` per `stubs:` (the `Duration` getters and `gateTimeout` as today); `parseBudgets` is today's `Budgets.load` body from `node` on: `Left(Failure.parse('tool/agentctl/config.yaml', 'budgets is not a map'))`, `'budgets.$key must be a positive int'`, `'budgets.system_prompt must be append or replace'`. Generated freezed part committed.
- The static `load` shim keeps today's signature: reads the text via `configText(ws, read)` (make `_configText` public in `config.dart` as `configText` for the shims), `loadYaml`, `parseBudgets(root?['budgets']).orThrow()` — so `config_test.dart`'s budgets cases pass unchanged (the `GateError` text is the `Failure.parse` message).
- `config.dart`: delete `Budgets`; `export 'chain/domain/entities/budgets.dart';`.
- The entity imports `../../../workspace.dart` and `../../../config.dart` (legacy; allowed) only for the shim; `ponytail:` the shim goes in 05-09.

## Don't

- Don't add the `export` to `config.dart` while it still declares the class (an export conflict): the test-writer imports the entity file directly at red, and the implementer deletes the old class and adds the export in the same green edit.

- Don't use json_serializable for the entity: the validation is the point.
- Don't change a default value or a key name.
