---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A13
---
# A13 · Given an fs failure a caller

Given an fs failure a caller catches today (`FileSystemException` in the crash
log, the SDK writability probe, the secret scan read; `PathNotFoundException` in the config
reader), then the caller folds the `Left` and surfaces the same outcome as today — the
secret-scan text with the OS message (`Permission denied`) where Dart's generic
`Cannot open file` was.
