---
id: 04-04
title: "HostEnvironment"
packages: [tool/agentctl]
tdd: strict
decisions: [D8, D23]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/host_environment.dart
  - tool/agentctl/lib/src/workspace/data/io_host_environment.dart
stubs: |
  // lib/src/workspace/domain/host_environment.dart
  abstract interface class HostEnvironment { String? operator [](String key); Map<String, String> get all; }
  // lib/src/workspace/data/io_host_environment.dart
  @LazySingleton(as: HostEnvironment)
  class IoHostEnvironment implements HostEnvironment {
    const IoHostEnvironment();
    @override String? operator [](String key) => throw UnimplementedError('tdd-stub');
    @override Map<String, String> get all => throw UnimplementedError('tdd-stub');
  }
  class MapHostEnvironment implements HostEnvironment {
    const MapHostEnvironment(Map<String, String> vars);
    @override String? operator [](String key) => throw UnimplementedError('tdd-stub');
    @override Map<String, String> get all => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/io_host_environment_test.dart
    cases:
      - "IoHostEnvironment answers a variable the process has, and null for one it lacks (A6)"
      - "IoHostEnvironment.all is the process environment (A6)"
      - "MapHostEnvironment answers from its map, and all is the map (A6)"
      - "configureDependencies resolves HostEnvironment to an IoHostEnvironment (A6)"
passes_at_red:
  - "configureDependencies resolves HostEnvironment to an IoHostEnvironment (A6)"
exemplar: tool/agentctl/test/workspace/data/system_clock_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/io_host_environment_test.dart test/core/di/injection_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): HostEnvironment"
---
# 04-04 · HostEnvironment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The process environment is an adapter the container provides, so the reads can move onto it (A6).

## Do

- `host_environment.dart`: the interface, as the note gives it.
- `io_host_environment.dart`: `IoHostEnvironment` (`@LazySingleton(as: HostEnvironment)`, `const` constructor, reads `Platform.environment`) and `MapHostEnvironment` (answers from its map, `all` returns it).
- Regenerate ([[specs/agentctl_legacy/notes/move_rules|move rules]]) so the container registers it.
- New `test/workspace/data/io_host_environment_test.dart` with the cases below, A6's values.

## Don't

- Don't migrate any read yet (04-05 on).
- Don't add a getter to `core/cli/agentctl_command.dart` (D23).
