---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D2
---
# D2 · Real scope

46 lib files touch the filesystem (about 210 direct `dart:io` lines, 150 `Workspace.exists/read/write`, 28 `writeAtomic`/`appendLine`/`readJson`), not 30 files; the op set includes bytes, recursive lists with entity types, copy, rename, mtime read and set, symlink resolution, temp dirs, an append sink and an fcntl lock. All of it migrates; ledger readers migrate too. (user)
