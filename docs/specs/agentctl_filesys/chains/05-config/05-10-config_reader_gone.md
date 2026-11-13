---
id: 05-10
title: "Delete ConfigReader; TrustedRoot on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D17, D5]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/entities/forbid_rule.dart
  - tool/agentctl/lib/src/config.dart
  - tool/agentctl/lib/src/orchestrator/trusted_root.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/config_test.dart test/agentctl_codegen_test.dart test/gates/domain/entities/forbid_rule_test.dart"
forbid: ['\bprint\(', 'ConfigReader', 'configText', 'PathNotFoundException', '\bFile\(', 'static .* load\(']
commit: "refactor(agentctl): delete ConfigReader; trusted root reads through FileStore"
---
# 05-10 · Delete ConfigReader; TrustedRoot on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_reader|ConfigReader]] · [[specs/agentctl_filesys/notes/trusted_root|TrustedRoot]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`config.dart` is an export barrel; the last direct `dart:io` file site outside `workspace/data/` is gone.

## Do

- `forbid_rule.dart`: delete the `load` shim and its legacy imports.
- `config.dart`: delete `ConfigReader`, `configText` and the `dart:io`/`yaml` imports; keep only the five `export` lines (the barrel; `ponytail:` until `agentctl_commands` rewrites importers).
- `trusted_root.dart`: `TrustedRoot(this.dir, this.ref, {this.files = const IoFileStore()})`; `read(rel)` → `files.read(p.join(dir, rel)).orThrow()`; `dart:io` import gone (keep `Platform` via `show` only if used).
- `test/config_test.dart` and `trusted_root_test.dart`: a case that passed a `read:` reader builds a `ConfigRepository` on the trusted path instead (setup/receiver only); `agentctl.dart`'s `topicRoot` is untouched.

## Don't

- Don't delete `config.dart`: eleven test files and the board interface import it (D17).
