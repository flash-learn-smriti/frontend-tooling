---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# ForbidRule

A `forbid_global:` rule: a regex no `lib/` line of any step may add, and why.

Where it lives: after 05-04 `tool/agentctl/lib/src/gates/domain/entities/forbid_rule.dart`
(freezed, `pattern`, `why`, `RegExp get regExp`), with `parseForbidGlobal(Object? node)`;
exported from `config.dart`.

## Facts

- `[]` when the file or key is absent; `forbid_global is not a list`,
  `forbid_global[$i] needs a non-empty $key`, `forbid_global[$i] pattern does not compile: $m`
  otherwise.
- Read by `plan_check.dart` and the `check` gate (`orchestrator_gates.dart`, from a
  `--config` file path).

## Decisions

D16.
