---
id: 05-06
title: "ConfigRepository"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D6]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/config_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/config_repository.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/repositories/config_repository_interface.dart
  abstract interface class ConfigRepositoryInterface {
    Either<Failure, AgentctlConfig?> board();
    Either<Failure, Budgets> budgets();
    Either<Failure, LadderConfig> ladder();
    Either<Failure, List<ForbidRule>> forbidGlobal();
  }
  // tool/agentctl/lib/src/workspace/data/repositories/config_repository.dart
  class ConfigRepository implements ConfigRepositoryInterface {
    const ConfigRepository(this.configPath, {this.files = const IoFileStore()});
    final String configPath; final FileStore files;
    // the four methods, each throwing UnimplementedError('tdd-stub')
  }
tests:
  - file: tool/agentctl/test/workspace/data/repositories/config_repository_test.dart
    cases:
      - "with no file board is Right(null), budgets and ladder are defaults and forbidGlobal is empty (A11)"
      - "the committed config.yaml loads to today's board, budgets, ladder and forbid_global values (A11)"
      - "a file that is not valid YAML is Left(Failure.parse) naming tool/agentctl/config.yaml (A11)"
      - "a bad budgets key is the parser's Failure, its message today's GateError text (A11)"
      - "the file is read once per call through the given FileStore (A11)"
passes_at_red: []
exemplar: tool/agentctl/test/gates/data/run_sh_launcher_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/repositories/config_repository_test.dart"
forbid: ['\bprint\(', 'throw GateError', 'ConfigReader']
commit: "feat(agentctl): ConfigRepository"
---
# 05-06 · ConfigRepository

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/memory_file_store|MemoryFileStore]].

## Goal

One adapter reads `config.yaml` through the store and hands each section to its parser (A11).

## Do

- `_root()`: `files.exists(configPath)` false → `Right(null)`; else `files.read(configPath)` mapped to `loadYaml`, a `YamlException` → `Left(Failure.parse('tool/agentctl/config.yaml', e.message))`.
- `board()` → `_root()` then `null` stays null, else `parseAgentctlConfig(root)`; `budgets()` → `parseBudgets(root?['budgets'])`; `ladder()` → `parseLadder(root?['ladder'])` then `parseRoles(root?['roles'], rungs.length)` into a `LadderConfig`; `forbidGlobal()` → `parseForbidGlobal(root?['forbid_global'])`.
- Tests use a `MemoryFileStore` seeded with the YAML text (the committed file read once via `File('config.yaml')` for the real-values case) and a recording subclass or `MockFileStore` for the read-once case (`test/support/mocks.dart` gains `class MockFileStore extends Mock implements FileStore {}`).

## Don't

- Don't register it in the container or add it to `constructedOnlyInData` (D6): callers construct it with a path.
- Don't change any parser; the repository only reads and dispatches.
