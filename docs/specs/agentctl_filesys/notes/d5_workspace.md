---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D5
---
# D5 · Workspace

`Workspace(root, shell, {gitDir, FileStore files = const IoFileStore()})` keeps its throwing `exists/read/write(rel)` as a facade over `files`; legacy code reaches the store through `ws.files` where it has a `Workspace`, else a `FileStore files = const IoFileStore()` parameter or field. An area data file outside `workspace/` cannot name `IoFileStore` (import layers): `ClaudeCli` takes `required FileStore files` (two construction sites), `ghCommand` uses `createTempDir`/`deleteTree` helpers with defaults in the legacy `state_file.dart` ([[specs/agentctl_filesys/notes/store_defaults|store defaults]]). (user: no objection)
