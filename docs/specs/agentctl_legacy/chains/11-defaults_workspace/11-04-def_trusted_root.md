---
id: 11-04
title: "TrustedRoot and gitDirOf require their file store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/trusted_root.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/orchestrator/repo_test.dart test/chain/presentation/run/preflight_restart_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the trusted root requires its file store"
---
# 11-04 · TrustedRoot and gitDirOf require their file store

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/file_store|FileStore]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `trusted_root.dart` or `repo.dart` (requirement 4).

## Do

- `trusted_root.dart`: `TrustedRoot(this.dir, this.ref, {required this.files})`; both constructions in `resolve` pass `ws.files`; drop the `io_file_store.dart` import.
- `repo.dart`: `gitDirOf(root, {required FileStore files})`; drop the import.
- Tests: the eight `TrustedRoot(` constructions pass `const IoFileStore()` or the test's own store.

## Don't

- Don't touch `Workspace` (11-05).
