---
id: 01-01
title: "ConfigFiles"
packages: [tool/agentctl]
tdd: strict
decisions: [D10, D17, D22]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/config_files.dart
  - tool/agentctl/lib/src/workspace/data/repositories/io_config_files.dart
stubs: |
  // lib/src/workspace/domain/repositories/config_files.dart
  abstract interface class ConfigFiles {
    /// The config.yaml at [path] (absolute).
    ConfigRepositoryInterface at(String path);
  }
  // lib/src/workspace/data/repositories/io_config_files.dart
  @LazySingleton(as: ConfigFiles)
  class IoConfigFiles implements ConfigFiles {
    IoConfigFiles(this.files);
    final FileStore files;
    @override
    ConfigRepositoryInterface at(String path) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/repositories/io_config_files_test.dart
    cases:
      - "at(path) reads the committed config.yaml to the same board, budgets, ladder and forbid_global as ConfigRepository (A10)"
      - "at(path) of a missing file gives ConfigRepository's defaults (A10)"
      - "at(path) of unparsable YAML gives the same parse Failure as ConfigRepository (A10)"
      - "at(path) reads through the injected FileStore, so two stores give two configs (A10)"
exemplar: tool/agentctl/test/workspace/data/repositories/config_repository_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/repositories/io_config_files_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): ConfigFiles opens a config.yaml at a path"
---
# 01-01 · ConfigFiles

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]].

## Goal

Code outside `data/` can read any `config.yaml` through an injected `ConfigFiles` instead of constructing `ConfigRepository` (A10).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.66.1` → `0.67.0` (this chain's only bump).
- `lib/src/workspace/domain/repositories/config_files.dart`: the `ConfigFiles` interface of the stubs, importing only `config_repository_interface.dart`.
- `lib/src/workspace/data/repositories/io_config_files.dart`: `IoConfigFiles` with `@LazySingleton(as: ConfigFiles)`; `at(path)` returns `ConfigRepository(path, files: files)`.
- Regenerate and commit `lib/src/core/di/injection.config.dart` (`dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root): `ConfigFiles` resolves as `IoConfigFiles` over the registered `FileStore`.
- Tests compare `IoConfigFiles(store).at(p)` with `ConfigRepository(p, files: store)` on `MemoryFileStore`s: the committed `config.yaml` (read as the exemplar does), an empty store, `'budgets: [\n'`, and two stores holding different `budgets.run_tokens` at the same path.

## Don't

- Don't change `ConfigRepository` or `ConfigRepositoryInterface`.
- Don't replace any existing `ConfigRepository(` construction here; later steps do (D17).
