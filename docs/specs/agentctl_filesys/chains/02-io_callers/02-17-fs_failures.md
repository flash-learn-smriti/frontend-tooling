---
id: 02-17
title: "Folded failures keep their text"
packages: [tool/agentctl]
tdd: characterize
decisions: [D7]
read: []
files: []
tests:
  - file: tool/agentctl/test/orchestrator/fs_failures_test.dart
    cases:
      - "the secret scan on an unreadable file throws GateError 'cannot read <path> for the secret scan: <OS message>' (A13)"
      - "flutterSdkProblem on a cache the process cannot write names the problem as today (A13)"
      - "readJson of a directory path is read as missing without throwing (A13)"
      - "Workspace.read of a missing file throws GateError '<path>: No such file or directory' (A13)"
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/fs_failures_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): folded filesystem failures keep their text"
---
# 02-17 · Folded failures keep their text

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_system_exception|FileSystemException]] · [[specs/agentctl_filesys/notes/gate_error|GateError]].

## Goal

The sites that caught a `FileSystemException` before chain 02 surface the same failure after it (A13), pinned once the migration is complete.

## Do

- Write the four cases against the real tree (a temp dir, a file with mode `000` via `ws.shell.run('chmod', …)` for the unreadable and unwritable cases, skipped when running as root); every case must pass at red — a failing one is a migration defect to fix by hand, never a case to loosen.
- No `lib/` change.

## Don't

- Don't change any `lib/` file or loosen a case: a failure is a migration defect.
