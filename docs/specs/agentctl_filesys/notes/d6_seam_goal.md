---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D6
---
# D6 · Seam goal

"No `dart:io` file API outside `lib/src/workspace/data/`", pinned by a `core/layout` rule in `structure_test.dart`; `const IoFileStore()`, `const IoLockStore()` and `ConfigRepository(path)` defaults are allowed in legacy classes like `SystemClock` (agentctl_repo D16) and are not added to `constructedOnlyInData`. Injecting the store into every class is `agentctl_commands`'. (user)
