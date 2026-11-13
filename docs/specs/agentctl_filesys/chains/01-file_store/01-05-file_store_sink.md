---
id: 01-05
title: "FileStore: openAppend and LineSink"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D10]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store_sink.dart
stubs: |
  // added to FileStore; implemented in part 'io_file_store_sink.dart' (bodies throw UnimplementedError('tdd-stub'))
  Either<Failure, LineSink> openAppend(String path);
  // io_file_store_sink.dart
  class _IoLineSink implements LineSink {
    _IoLineSink(this._sink);
    final IOSink _sink;
    @override void writeln(String line) => throw UnimplementedError('tdd-stub');
    @override Future<void> close() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/io_file_store_sink_test.dart
    cases:
      - "lines written through the sink are in the file after close, each ending in a newline (A5)"
      - "openAppend keeps the file's earlier content and appends after it (A5)"
      - "openAppend creates the parent directory (A5)"
      - "openAppend of a path that is a directory is a Left (A5)"
      - "a second sink on the same path after close appends after the first's lines (A5)"
passes_at_red: []
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_file_store_sink_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): FileStore openAppend and LineSink"
---
# 01-05 · FileStore: openAppend and LineSink

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/line_sink|LineSink]] · [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]].

## Goal

The transcript writer of `ClaudeCli` can stream lines through the store (A5).

## Do

- `io_file_store.dart` gets `part 'io_file_store_sink.dart';` and forwards `openAppend`.
- `openAppend`: `FileSystemEntity.typeSync(path) == directory` → `Left(Failure.fileSystem(path, 'Is a directory'))` first (`openWrite` opens lazily, so its error would surface only at `close`); else create the parent and `File(path).openWrite(mode: FileMode.append)` wrapped in `_IoLineSink`.
- `writeln` is `_sink.writeln(line)`; `close` awaits `_sink.close()`.

## Don't

- Don't buffer or flush per line: `IOSink` semantics are what `ClaudeCli` has today.
- Don't change `claude_cli.dart` yet (02-12).
