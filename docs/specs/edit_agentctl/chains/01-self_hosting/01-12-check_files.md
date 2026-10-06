---
id: 01-12
title: "check: files and forbid beyond lib/ in agentctl"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D9, D30]
read: ["tool/agentctl/lib/src/commands/orchestrator_gates.dart"]
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
tests:
  - file: tool/agentctl/test/check_gate_test.dart
    cases:
      - "check fails a tool/agentctl step whose agent changed an unlisted config.yaml (A14)"
      - "check passes when config.yaml is listed in files (A14)"
      - "check ignores generated files and pubspec.yaml in tool/agentctl (A14)"
      - "a forbid pattern matching a line added to tool/agentctl/hooks fails check (A31)"
      - "(guard) check still limits a Flutter package step to its listed lib files"
passes_at_red: ["check passes when config.yaml is listed in files (A14)", "(guard) check still limits a Flutter package step to its listed lib files"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/check_gate_test.dart"]
forbid: []
commit: "feat(agentctl): check holds agentctl steps to files and forbid"
---
# 01-12 · check: files and forbid beyond lib/ in agentctl

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

A `tool/agentctl` step changes only the files it lists, and every added non-test line obeys `forbid:`.

## Do

- `_handWrittenLib` → `_handWritten(ctx, path)`: for `tool/agentctl` any path under it but `test/`, generated files, `pubspec.yaml`, `pubspec_overrides.yaml`, `.dart_tool/`, `build/`; other packages as today.
- `_addedIn(ctx, base, …)`: for `tool/agentctl` the "lib" set is every non-test file under it; `forbid:` and `forbid_global` use it.
- The `outside_files` key and message shape stay.

## Don't

- Don't make `outside_files` human-only: a fixer can revert an unlisted edit.
