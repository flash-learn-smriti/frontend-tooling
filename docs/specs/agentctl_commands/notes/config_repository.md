---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# ConfigRepository

The `data/` adapter that reads `tool/agentctl/config.yaml` into board, budgets, ladder and
`forbid_global` values.

Where it lives: `lib/src/workspace/data/repositories/config_repository.dart`; its interface is
[[specs/agentctl_commands/notes/config_repository_interface|ConfigRepositoryInterface]].

## Facts

- `ConfigRepository(path, {files = const IoFileStore()})`; an absent file reads as defaults,
  unparsable YAML is a parse `Failure`. Unchanged by this feature.
- A file in an area may not construct it (another area's `data/`); such code uses
  [[specs/agentctl_commands/notes/config_files|ConfigFiles]] instead. Legacy files
  (`probe_context.dart`), the entry points and tests still construct it.

## Decisions

D17
