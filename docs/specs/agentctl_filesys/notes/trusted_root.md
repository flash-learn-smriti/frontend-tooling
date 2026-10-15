---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# TrustedRoot

Where a run reads agentctl's own files from: the worktree, or under self hosting the
merge-base checkout that `tool/agentctl_trusted.sh` prepared.

Where it lives: `tool/agentctl/lib/src/orchestrator/trusted_root.dart`.

## Facts

- `read(rel)` is `File(p.join(dir, rel)).readAsStringSync()`: the last direct `dart:io` site
  after chain 02, because `config.dart`'s `_configText` catches its `PathNotFoundException`.
  05-10 moves it onto the store (`files.read(...).orThrow()`) once `ConfigReader` is gone.
- Used by `entry.dart` (`snapshotTooling`, the config copy) and, until 05-08, by
  `agentctl.dart`'s `agentctlRead`.

## Decisions

D16.
