---
tags:
  - spec-note
topic: agentctl_legacy
kind: component
---
# HostEnvironment

The process environment as an adapter: the only way `lib/` reads an environment variable.

Where it lives: `tool/agentctl/lib/src/workspace/domain/host_environment.dart` (`HostEnvironment`);
`tool/agentctl/lib/src/workspace/data/io_host_environment.dart` (`IoHostEnvironment`,
`MapHostEnvironment`).

## Facts

- `abstract interface class HostEnvironment { String? operator [](String key); Map<String, String> get all; }`
- `IoHostEnvironment` reads `Platform.environment`; `@LazySingleton(as: HostEnvironment)`, root
  scope, `const` constructor.
- `MapHostEnvironment(Map<String, String> vars)`, `const`; `[]` answers from the map, `all` is the map. For tests.
- Commands read it as `GetIt.instance<HostEnvironment>()`; a function below a command takes
  `required HostEnvironment host` (or `required Map<String, String> env` where today's code
  already takes a map). `test/support/command_harness.dart` registers `MapHostEnvironment(const {})`.
- Transitional fallbacks are written `host?.all ?? Platform.environment` (no `data/` import).
- `bin/gen.dart` keeps its own `ENV` read: an entry point, outside `lib/`.

## Decisions

D8, D9, D23.
