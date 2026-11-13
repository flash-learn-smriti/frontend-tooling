---
tags:
  - spec-note
topic: agentctl_filesys
kind: term
---
# ConfigReader

`typedef ConfigReader = String Function(String rel)` in `tool/agentctl/lib/src/config.dart`: how a
run under self hosting hands the loaders the trusted root's reader, so no loader sees a
`config.yaml` an agent wrote.

## Facts

- Today's `_configText(ws, read)` calls `read('tool/agentctl/config.yaml')` and catches
  `PathNotFoundException` for "absent"; `agentctl.dart`'s `agentctlRead` and `entry.dart`'s
  `loadRunConfig` pass `TrustedRoot.read`.
- Replaced by giving [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] the
  config *file path* (the trusted root's or the worktree's); the typedef, `configText` and the
  static `load(ws, {read})` shims go in 05-09 and 05-10.

## Decisions

D16.
