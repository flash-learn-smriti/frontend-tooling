---
id: 11-05
title: "Workspace requires its file store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/workspace.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/workflow_git_test.dart test/self_hosting_paths_test.dart test/check_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): Workspace requires its file store"
---
# 11-05 · Workspace requires its file store

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/file_store|FileStore]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `workspace.dart` (requirement 4).

## Do

- `workspace.dart`: `required this.files`; drop the `io_file_store.dart` import.
- Tests: every `Workspace(` construction without `files:` (about 70 in about 45 files) passes `files: const IoFileStore()`, or the test's own store where it has one; a mechanical, argument-only edit.

## Don't

- Don't swap a test's real store for a memory one or back.
- Don't edit any other line of a test.
