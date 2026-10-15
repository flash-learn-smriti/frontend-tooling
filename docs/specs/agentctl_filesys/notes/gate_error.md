---
tags:
  - spec-note
topic: agentctl_filesys
kind: term
---
# GateError

The thrown form of a gate failure (`tool/agentctl/lib/src/result.dart`): `GateError(message, {transient})`.

## Facts

- `orThrow()` (`core/failure_bridge.dart`) throws a `GateError(failure.message)` for every
  `Failure` but `infra`; so `Failure.fileSystem(path, reason)` surfaces as
  `GateError('$path: $reason')` and `Failure.parse(source, reason)` as `GateError('$source: $reason')`.
- Why the config parsers can keep today's texts without throwing: `Failure.parse('tool/agentctl/config.yaml', reason).message`
  is exactly the string `config.dart` throws today.

## Decisions

D7, D16.
