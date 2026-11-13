---
id: 02-03
title: "Entry: trusted binary, sandbox layout and settings on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/self_hosting_paths_test.dart test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): entry trusted binary, sandbox layout and settings on FileStore"
---
# 02-03 · Entry: trusted binary, sandbox layout and settings on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The remaining `dart:io` file sites of `entry.dart` use the store; the file keeps `dart:io` only for `Platform`, `pid`, `exit` and `stdout`.

## Do

- `_compileTrusted`: stamp and `.sha` via `ws.files.exists`/`read`; the binary swap is `ws.files.copy(bin, '$target.tmp').orThrow()` then `ws.files.rename('$target.tmp', target).orThrow()`; `writeAtomic(..., files: ws.files)`.
- `sandboxLayout`: the `/tmp` scan with `ws.files.exists('/tmp')` and `ws.files.list('/tmp')` (same filter); the sysctl read with `ws.files.read('/proc/sys/kernel/apparmor_restrict_unprivileged_userns')` folded to the same default when `Left`; the git common dir with `ws.files.resolveLinks(...)`; the socket check with `ws.files.type(path, followLinks: false)`.
- `writeSettings`: `writeAtomic(paths.settings(role), …, files: ws.files)` per role.
- Change the `dart:io` import to `show Platform, pid, exit, stdout` (whatever the file still uses) so the direct-io rule can pass later.

## Don't

- Don't change the probe order or the layout values `sandboxLayout` returns.
- Don't touch `DateTime.now()` at the status `onWrite` (03-03).
