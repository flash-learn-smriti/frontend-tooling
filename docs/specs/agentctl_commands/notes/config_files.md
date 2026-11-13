---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# ConfigFiles

Opens a `config.yaml` at a path, so code outside `data/` reads config without constructing
`ConfigRepository`.

Where it lives: `lib/src/workspace/domain/repositories/config_files.dart` (the interface) and
`lib/src/workspace/data/repositories/io_config_files.dart` (`IoConfigFiles`,
`@LazySingleton(as: ConfigFiles)`), both from 01-01.

## Facts

- `ConfigRepositoryInterface at(String path)` returns `ConfigRepository(path, files: files)`
  over the injected `FileStore`: the same values and the same `Failure`s.
- It replaces each `ConfigRepository(` construction in a file that moves into an area:
  `check` (02-03), `planCheck` and `planIssues` (04-01, 04-06), `publishPlan` (04-02) and
  `loadRunConfig` (05-06). `probe_context.dart` stays legacy and constructs its own (03-03).
- Callers resolve it with `GetIt.instance<ConfigFiles>()` (`lib/agentctl.dart`) or take it as
  a parameter (`Preflight`'s constructor, `loadRunConfig`). Tests pass
  `IoConfigFiles(store)`.
- The container's `IoConfigFiles` reads through the root `FileStore`, where today's code read
  through `ws.files`: the same `IoFileStore` in production; tests pass the workspace's store.

## Decisions

D17, D18
