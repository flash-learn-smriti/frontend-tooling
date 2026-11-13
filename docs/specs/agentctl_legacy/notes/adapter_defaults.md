---
tags:
  - spec-note
topic: agentctl_legacy
kind: rule
---
# Adapter defaults

How a `const` system-adapter default (`= const IoFileStore()`, `= const SystemClock()`,
`const IoLockStore()`, `const IoProcessControl(SystemClock())`) leaves a parameter.

## Facts

- The parameter becomes `required`; nothing else of the signature changes. The file drops the
  `workspace/data/` import the default needed.
- Each lib caller passes a value it already holds (`ws.files`, a `clock` field, `support.clock`,
  `agents.clock`). A command class (`lib/src/<area>/presentation/commands/*_command.dart`)
  resolves it from the root scope: `GetIt.instance<FileStore>()`, `<Clock>()`, `<LockStore>()`,
  `<ProcessControl>()`, `<HostEnvironment>()`. `lib/agentctl.dart` and `orchestrator/entry.dart`
  (later `core/di/chain_run_root.dart`) may build adapters, `const` included.
- A caller with nothing in scope grows its own required parameter, up to a command or the entry.
- Callers that rely on the default pass it explicitly first, while the default still exists; the
  declaring file goes required last. Where the callers exceed a step, the parameter is added
  nullable first (unused, or keeping today's fallback), the callers migrate, then it goes required.
- A run-scope injectable that gains a constructor field takes it from the container
  (`required this.clock`); regenerate the container ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Tests that relied on the default pass `const IoFileStore()`, `const SystemClock()`, a
  `MemoryFileStore` or the test's `FakeClock`: whatever the test's other calls already use.
- A default inside a `data/` file stays when it needs only its own area's `data/` (`IoShell`'s
  process control). `gh_command.dart` may not import `workspace/data/`, so `ghCommand` grows `files`.

## Decisions

D13, D14.
