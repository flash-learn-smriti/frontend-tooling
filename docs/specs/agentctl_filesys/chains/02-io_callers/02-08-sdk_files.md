---
id: 02-08
title: "SDK manifest, native assets and agent settings on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
  - tool/agentctl/lib/src/orchestrator/native_assets.dart
  - tool/agentctl/lib/src/orchestrator/agent_settings.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/sdk_manifest_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): sdk manifest, native assets and agent settings on FileStore"
---
# 02-08 · SDK manifest, native assets and agent settings on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The Flutter SDK walks, the native-asset seed copy and the settings listings use the store.

## Do

- `sdk_manifest.dart`: the function(s) that list SDK entries take `{FileStore files = const IoFileStore()}`; `files.type` for file/dir checks, `files.list(dir, recursive: true)`, `files.read` for `flutter.version.json`, `files.exists`/`writeAtomic(files:)`/`read` for the manifest.
- `native_assets.dart`: `files.list(cache, recursive: true)` to find `download-*` dirs; `_copy` walks with `files.list(from, recursive: true)` and `files.copy` per file, skipping `.lock` as today.
- `agent_settings.dart`: the non-recursive listings via `files.list(...)` with the same filters; a `FileStore` parameter with the usual default on the function that lists.
- Remove the `dart:io` imports (keep `Platform` via `show` where used).

## Don't

- Don't change the manifest's JSON (it is written with `JsonEncoder.withIndent` today — keep that encoder).
- Don't change which native-asset files are copied.
