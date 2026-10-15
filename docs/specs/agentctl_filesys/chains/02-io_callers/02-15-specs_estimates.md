---
id: 02-15
title: "Spec loading and estimates on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/spec.dart
  - tool/agentctl/lib/src/estimates.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/estimates_test.dart test/self_hosting_test.dart test/core/layout/placement_rules_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): spec loading and estimates on FileStore"
---
# 02-15 · Spec loading and estimates on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`Plan.load` and the estimates scan list and read through the store; `gh_command.dart` follows in 02-16.

## Do

- `spec.dart` `Plan.load`: chain dirs via `ws.files.list(ws.abs(chainsDir))` (directories), step files per chain via `list` (files, `.md`), reads via the facade; keep today's sort order.
- `estimates.dart`: the specs root via `ws.files.list` (directories), each `requirements.md` via `ws.exists`/`ws.read`.
- Remove the `dart:io` imports.

## Don't

- Don't change the chain/step ordering `Plan.load` produces: `plan-check` and the briefs depend on it.
