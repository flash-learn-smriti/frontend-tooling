---
id: 04-03
title: "pre_bash.sh denies every pub dependency command"
packages: [tool/agentctl]
tdd: strict
decisions: [D14]
read: []
files:
  - tool/agentctl/hooks/pre_bash.sh
tests:
  - file: tool/agentctl/test/read_hooks_test.dart
    cases:
      - "denies flutter and dart pub add and remove, saying dependencies and versions are the plan's (A8)"
      - "denies pub get, upgrade and downgrade with the same message (A8)"
      - "denies them for a read-only role too (A8)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/read_hooks_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): agents cannot run pub add or pub remove"
---
# 04-03 · pre_bash.sh

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

An agent that tries to change dependencies from the shell is told they are the plan's (A8).

## Do

- `hooks/pre_bash.sh`: the pub check matches `(get|add|remove|upgrade|downgrade)` and denies
  with the pubspec guard note's message; it stays before the role split.
- New cases join the `pre_bash.sh` group of `read_hooks_test.dart` with its helpers: as the
  `implementer`, `flutter pub add collection` and `dart pub remove equatable`, and `flutter pub get`,
  `dart pub upgrade`, `flutter pub downgrade`; as the `arbiter`, `dart pub add x`. Each exits 2
  with `dependencies and versions are the plan's` on stderr.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't touch the other checks of `pre_bash.sh`.
