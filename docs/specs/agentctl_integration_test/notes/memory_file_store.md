---
tags:
  - spec-note
topic: agentctl_integration_test
kind: component
---
# MemoryFileStore

The in-memory `FileStore` agentctl tests build a `Workspace` on: `Workspace('/w', shell, files: MemoryFileStore())`. Tests seed it with `pubspec.yaml`, `linux/CMakeLists.txt`, test files and SDK artifact paths; `ws.files.exists` reads it.
