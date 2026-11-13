---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# LineSink

What `FileStore.openAppend` returns: an append-mode line writer for the claude transcript.

Where it lives: `tool/agentctl/lib/src/workspace/domain/file_store.dart`,
`abstract interface class LineSink { void writeln(String line); Future<void> close(); }`.

## Facts

- The `IoFileStore` implementation wraps `File.openWrite(mode: FileMode.append)`; `close`
  awaits the `IOSink`'s `close`. The parent directory is created on open.
- `ClaudeCli` calls `writeln` once per stdout line and once with `# stderr: …` when stderr
  is not empty, then `close`, exactly as today.

## Decisions

D10.
