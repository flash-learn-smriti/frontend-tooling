---
tags:
  - spec-note
topic: agentctl_filesys
kind: term
---
# FileSystemException

What `dart:io` throws on a failed file operation (`PathNotFoundException` is its subclass).

## Facts

- [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]] catches it in every method and
  returns `Left(Failure.fileSystem(path, e.osError?.message ?? e.message))`; nothing outside
  `workspace/data/` catches or throws it after chain 02.
- Sites that catch it today — `run_chain.dart` (crash log), `paths.dart` (SDK writability
  probe), `secrets.dart` (`_readText`), `locks.dart`, `config.dart` (`PathNotFoundException`) —
  fold the `Left` instead and keep their surfaced text (A13).

## Decisions

D7.
