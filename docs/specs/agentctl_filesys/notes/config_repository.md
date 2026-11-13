---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# ConfigRepository

Reads `tool/agentctl/config.yaml` once through the
[[specs/agentctl_filesys/notes/file_store|FileStore]] and hands each section to its pure
parser.

Where it lives: `tool/agentctl/lib/src/workspace/domain/repositories/config_repository_interface.dart`
(`abstract interface class ConfigRepositoryInterface`) and
`tool/agentctl/lib/src/workspace/data/repositories/config_repository.dart`
(`class ConfigRepository implements ConfigRepositoryInterface`, `ConfigRepository(String configPath, {FileStore files = const IoFileStore()})`).

## Facts

```dart
abstract interface class ConfigRepositoryInterface {
  Either<Failure, AgentctlConfig?> board();        // null when the file is absent
  Either<Failure, Budgets> budgets();               // defaults when absent
  Either<Failure, LadderConfig> ladder();           // defaults when absent
  Either<Failure, List<ForbidRule>> forbidGlobal(); // [] when absent
}
```

- `configPath` is a file: the worktree's `ws.abs('tool/agentctl/config.yaml')`, the trusted
  root's `p.join(root.dir, 'tool/agentctl/config.yaml')`, or a gate's `--config` path.
  Error texts always say `tool/agentctl/config.yaml`, as today.
- A missing file: `exists` false → the defaults above. YAML that fails `loadYaml` is
  `Left(Failure.parse('tool/agentctl/config.yaml', e.message))`.
- The parsers (`parseBudgets(Object? node)`, `parseLadder(Object? node)`,
  `parseRoles(Object? node, int rungCount)`, `parseForbidGlobal(Object? node)`,
  `parseAgentctlConfig(Object? root)`) are pure, live beside their entities in `domain/`, take
  the decoded `YamlMap`/`YamlList` node and return `Left(Failure.parse('tool/agentctl/config.yaml', reason))`.
  Today's reasons, word for word (`$p` = `tool/agentctl/config.yaml`; `Failure.parse`'s
  `message` is `'$p: $reason'`, which `orThrow()` makes the `GateError` text):
  - `missing $dotted` (any required board key or `steps_per_day`)
  - `budgets is not a map`; `budgets.$key must be a positive int`;
    `budgets.system_prompt must be append or replace`
  - `ladder must be a non-empty list`; `ladder[$i].$key must be one of ${allowed.join(', ')}`;
    `ladder[$i] needs a model and an effort`
  - `roles is not a map`; `roles.$name is not a ladder role (${ladderRoles.join(', ')})`;
    `roles.$name needs start_rung and/or max_rung`;
    `roles.$name.$field must be a rung from 1 to $rungCount`;
    `roles.$name start_rung ${start ?? 1} is beyond its max_rung ${max ?? rungCount}`
  - `forbid_global is not a list`; `forbid_global[$index] needs a non-empty $key`;
    `forbid_global[$index] pattern does not compile: ${e.message}`
- Not in `constructedOnlyInData`: legacy commands construct it with a path (D6).

## Decisions

D16, D17.
